import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dartssh2/dartssh2.dart';

import 'package:sshub/core/logging/app_log.dart';
import 'package:sshub/features/ssh/data/datasources/known_hosts_datasource.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_connection_repository.dart';
import 'package:sshub/features/ssh/domain/services/login_prompter.dart';

// Builds an authenticated SSH client. Shared by the shell and SFTP
// repositories so both go through the same host key verification and report
// the same failures.
class SshClientFactory {
  final KnownHostsDatasource _knownHosts;
  final LoginPrompter _prompter;
  const SshClientFactory(this._knownHosts, this._prompter);

  Future<SSHClient> authenticated(SshServer server) async {
    final usesKey = server.authType == AuthType.key;
    if ((usesKey ? server.privateKey : server.password).isEmpty) {
      throw SshConnectionException(
        "No stored ${usesKey ? 'private key' : 'password'} "
        "for ${server.label}.",
      );
    }
    final password = usesKey ? null : server.password;
    final identities = usesKey
        ? _identities(
            server.privateKey,
            server.passphrase.isEmpty ? null : server.passphrase,
          )
        : null;
    try {
      final socket = await SSHSocket.connect(
        server.host,
        server.port,
        timeout: const Duration(seconds: 10),
      );
      final deadline = _SignInDeadline(const Duration(seconds: 30));
      var hostKeyRejected = false;
      var cancelled = false;
      var savedPassword = password;

      late final SSHClient client;
      client = SSHClient(
        socket,
        username: server.username,
        algorithms: _algorithms,
        identities: identities,
        onPasswordRequest: password == null ? null : () => password,
        onVerifyHostKeyBlob: (type, fingerprint, hostKey) async {
          final trusted = await _verifyHostKey(
            server,
            type,
            utf8.decode(fingerprint),
            hostKey,
          );
          hostKeyRejected = !trusted;
          return trusted;
        },
        onUserInfoRequest: (request) async {
          final answers = List<String?>.filled(request.prompts.length, null);
          final asked = request.prompts.indexWhere(_asksForPassword);
          if (asked != -1) {
            answers[asked] = savedPassword;
            savedPassword = null;
          }
          final open = [
            for (final (index, prompt) in request.prompts.indexed)
              if (answers[index] == null)
                LoginPrompt(prompt.promptText, echo: prompt.echo),
          ];
          if (open.isNotEmpty) {
            final typed = await deadline.pausedDuring(
              () => _prompter.ask(
                server,
                LoginChallenge(
                  title: request.name,
                  instruction: request.instruction,
                  prompts: open,
                ),
                abandoned: client.done.then((_) {}, onError: (_) {}),
              ),
            );
            if (typed == null) {
              cancelled = !client.isClosed;
              return null;
            }
            final remaining = typed.iterator;
            for (final (index, answer) in answers.indexed) {
              if (answer == null && remaining.moveNext()) {
                answers[index] = remaining.current;
              }
            }
          }
          return [for (final answer in answers) answer ?? ''];
        },
      );

      // A server that accepts the socket then stalls during key exchange would
      // otherwise hang here for good.
      try {
        await Future.any([client.authenticated, deadline.expired]);
      } catch (e) {
        client.close();
        if (hostKeyRejected) {
          throw const SshConnectionException(_hostKeyChanged);
        }
        if (cancelled) throw const SshSignInCancelled();
        if (e is TimeoutException) {
          throw const SshConnectionException(
            "The server accepted the connection but never finished signing in.",
          );
        }
        rethrow;
      } finally {
        deadline.cancel();
      }
      return client;
    } on SSHAuthFailError catch (e, st) {
      appLog("SSH auth failed for ${server.username}@${server.host}", e, st);
      throw SshConnectionException(
        server.authType == AuthType.key
            ? "The server rejected the key for ${server.username}."
            : "Authentication failed. Check the username and password.",
      );
    } on SocketException catch (e, st) {
      appLog("SSH socket error for ${server.host}:${server.port}", e, st);
      throw SshConnectionException(
        "Could not reach ${server.host}:${server.port}.",
      );
    } on TimeoutException catch (e, st) {
      appLog("SSH connect timed out for ${server.host}", e, st);
      throw SshConnectionException("Connection to ${server.host} timed out.");
    } on SshConnectionException {
      rethrow;
    } catch (e, st) {
      appLog("SSH connect failed for ${server.host}:${server.port}", e, st);
      throw SshConnectionException("Could not connect: ${_reason(e)}");
    }
  }

  List<SSHKeyPair> _identities(String privateKey, String? passphrase) {
    try {
      return SSHKeyPair.fromPem(privateKey, passphrase);
    } on SSHKeyDecryptError {
      throw const SshConnectionException(
        "Wrong passphrase for the private key.",
      );
    } catch (_) {
      throw const SshConnectionException("Invalid or unsupported private key.");
    }
  }

  static const _hostKeyChanged =
      "The server's host key changed since the last connection. This could "
      "be a man-in-the-middle attack, so the connection was refused. If you "
      "rebuilt or reinstalled this server, use Forget host key from the "
      "server's menu, then connect again.";

  // Older servers offer nothing newer, so these stay available as a last resort.
  static final _algorithms = SSHAlgorithms(
    kex: [
      ...const SSHAlgorithms().kex,
      SSHKexType.dh14Sha1,
      SSHKexType.dhGexSha1,
    ],
    hostkey: [...const SSHAlgorithms().hostkey, SSHHostkeyType.rsaSha1],
    cipher: [
      ...const SSHAlgorithms().cipher,
      SSHCipherType.aes256cbc,
      SSHCipherType.aes128cbc,
    ],
  );

  static final _oneTimeWords = RegExp(
    r'one.?time|otp|code|token|verification|new|retype',
    caseSensitive: false,
  );

  static bool _asksForPassword(SSHUserInfoPrompt prompt) =>
      !prompt.echo &&
      prompt.promptText.toLowerCase().contains('password') &&
      !_oneTimeWords.hasMatch(prompt.promptText);

  static String _reason(Object error) => switch (error) {
    SSHAuthAbortError(reason: final SSHMessageError cause) => cause.message,
    SSHAuthAbortError() => "the server closed the connection.",
    SSHMessageError(:final message) => message,
    _ => '$error',
  };

  // Trust on first use: store the fingerprint, then refuse if it ever changes.
  Future<bool> _verifyHostKey(
    SshServer server,
    String type,
    String fingerprint,
    Uint8List hostKey,
  ) async {
    final known = await _knownHosts.fingerprintFor(
      server.host,
      server.port,
      type,
    );
    if (known == fingerprint) return true;
    // Fingerprints saved by 4.11 and earlier are MD5; a match upgrades them.
    if (known != null && known != _md5Of(hostKey)) return false;
    await _knownHosts.remember(server.host, server.port, type, fingerprint);
    return true;
  }

  static String _md5Of(Uint8List hostKey) => md5
      .convert(hostKey)
      .bytes
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join(':');
}

class _SignInDeadline {
  final Duration _limit;
  final _expired = Completer<Never>();
  Timer? _timer;
  bool _finished = false;

  _SignInDeadline(this._limit) {
    _start();
  }

  Future<Never> get expired => _expired.future;

  void _start() => _timer = Timer(
    _limit,
    () => _expired.completeError(TimeoutException("Sign-in", _limit)),
  );

  Future<T> pausedDuring<T>(Future<T> Function() action) async {
    _timer?.cancel();
    try {
      return await action();
    } finally {
      if (!_finished) _start();
    }
  }

  void cancel() {
    _finished = true;
    _timer?.cancel();
  }
}
