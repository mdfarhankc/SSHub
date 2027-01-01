import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/sftp/domain/entities/remote_file.dart';
import 'package:sshub/features/sftp/domain/usecases/open_sftp_session.dart';
import 'package:sshub/features/sftp/presentation/cubit/file_viewer_cubit.dart';
import 'package:sshub/features/sftp/presentation/cubit/sftp_cubit.dart';
import 'package:sshub/features/ssh/domain/entities/ssh_server.dart';
import 'package:sshub/features/ssh/domain/usecases/connect_to_server.dart';
import 'package:sshub/features/ssh/presentation/cubit/terminal_cubit.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_session.dart';

part 'workspace_sessions_state.dart';

// Owns every open tab, terminal or file browser. Sessions are created here
// rather than by a route so they survive tab switches and popping back to Home;
// that also makes closing them this cubit's job.
class WorkspaceSessionsCubit extends Cubit<WorkspaceSessionsState> {
  final ConnectToServer _connectToServer;
  final OpenSftpSession _openSftpSession;
  final SettingsCubit _settings;

  WorkspaceSessionsCubit(
    this._connectToServer,
    this._openSftpSession,
    this._settings,
  ) : super(const WorkspaceSessionsState());

  // Each session is a live connection with its own keepalive, so the tab count
  // is capped rather than left unbounded.
  static const maxSessions = 10;

  bool get isFull => state.sessions.length >= maxSessions;

  // Opens a terminal tab. [focusExisting] reuses an open terminal for the same
  // server, which is what tapping the server in the list means; the "+" button
  // passes false to stack a second one on purpose. Openers return false when the
  // tab limit blocked them.
  bool openTerminal(SshServer server, {bool focusExisting = true}) {
    if (focusExisting && _focus(server, WorkspaceKind.terminal)) {
      return true;
    }
    if (isFull) return false;
    final scrollback = _settings.state.settings.terminalScrollback;
    _add(
      TerminalWorkspaceSession(
        TerminalCubit(_connectToServer, server, scrollback: scrollback),
      ),
    );
    return true;
  }

  // Opens a file browser tab, focusing an open one for the same server first.
  bool openFiles(SshServer server, {bool focusExisting = true}) {
    if (focusExisting && _focus(server, WorkspaceKind.files)) return true;
    if (isFull) return false;
    _add(FileWorkspaceSession(SftpCubit(_openSftpSession, server, _settings)));
    return true;
  }

  // Opens a file from [source]'s browser as its own tab, borrowing that
  // connection. Reopening the same file focuses the existing tab.
  bool openFileViewer(RemoteFile file, SftpCubit source) {
    final existing = state.sessions.indexWhere(
      (s) =>
          s is FileViewerWorkspaceSession &&
          s.source == source &&
          s.file.path == file.path,
    );
    if (existing != -1) {
      setActive(existing);
      return true;
    }
    if (isFull) return false;
    final session = source.session;
    if (session == null) return true;
    final maxBytes = _settings.state.settings.fileViewerMaxMb * 1024 * 1024;
    _add(
      FileViewerWorkspaceSession(
        FileViewerCubit(session, file, maxBytes: maxBytes),
        source,
        file,
      ),
    );
    return true;
  }

  bool _focus(SshServer server, WorkspaceKind kind) {
    final index = state.sessions.indexWhere(
      (s) => s.kind == kind && s.server.id == server.id,
    );
    if (index == -1) return false;
    setActive(index);
    return true;
  }

  void _add(WorkspaceSession session) => emit(
    WorkspaceSessionsState(
      sessions: [...state.sessions, session],
      activeIndex: state.sessions.length,
      beside: state.beside,
      besideOnLeft: state.besideOnLeft,
    ),
  );

  void setActive(int index) {
    if (index < 0 || index >= state.sessions.length) return;
    final swaps = state.sessions[index] == state.beside;
    emit(
      WorkspaceSessionsState(
        sessions: state.sessions,
        activeIndex: index,
        beside: swaps ? state.active : state.beside,
        besideOnLeft: swaps ? !state.besideOnLeft : state.besideOnLeft,
      ),
    );
  }

  void activate(WorkspaceSession session) =>
      setActive(state.sessions.indexOf(session));

  void split(
    WorkspaceSession left,
    WorkspaceSession right, {
    required WorkspaceSession focus,
  }) {
    final sessions = state.sessions;
    if (left == right ||
        !sessions.contains(left) ||
        !sessions.contains(right)) {
      return;
    }
    emit(
      WorkspaceSessionsState(
        sessions: sessions,
        activeIndex: sessions.indexOf(focus),
        beside: focus == left ? right : left,
        besideOnLeft: focus == right,
      ),
    );
  }

  void unsplit(WorkspaceSession keep) => emit(
    WorkspaceSessionsState(
      sessions: state.sessions,
      activeIndex: state.sessions.indexOf(keep),
    ),
  );

  void closeSession(int index) {
    if (index < 0 || index >= state.sessions.length) return;
    final target = state.sessions[index];
    // Closing a browser also closes the file viewers that borrowed it.
    final toClose = <WorkspaceSession>{target};
    if (target is FileWorkspaceSession) {
      for (final s in state.sessions) {
        if (s is FileViewerWorkspaceSession && s.source == target.cubit) {
          toClose.add(s);
        }
      }
    }
    for (final s in toClose) {
      s.close();
    }
    final remaining = [
      for (final s in state.sessions)
        if (!toClose.contains(s)) s,
    ];
    if (remaining.isEmpty) {
      emit(const WorkspaceSessionsState());
      return;
    }
    final beside = remaining.contains(state.beside) ? state.beside : null;
    final activeSurvived = remaining.contains(state.active);
    final shown = activeSurvived ? state.active : beside;
    emit(
      WorkspaceSessionsState(
        sessions: remaining,
        activeIndex: shown != null
            ? remaining.indexOf(shown)
            : (index < remaining.length ? index : remaining.length - 1),
        beside: activeSurvived ? beside : null,
        besideOnLeft: activeSurvived && beside != null && state.besideOnLeft,
      ),
    );
  }

  // Closes every session except the one at [keepIndex], which becomes active.
  void closeOthers(int keepIndex) {
    if (keepIndex < 0 || keepIndex >= state.sessions.length) return;
    final kept = state.sessions[keepIndex];
    // A kept file viewer still needs the browser it borrowed.
    final keep = <WorkspaceSession>{kept};
    if (kept is FileViewerWorkspaceSession) {
      for (final s in state.sessions) {
        if (s is FileWorkspaceSession && s.cubit == kept.source) keep.add(s);
      }
    }
    for (final session in state.sessions) {
      if (!keep.contains(session)) session.close();
    }
    final remaining = [
      for (final s in state.sessions)
        if (keep.contains(s)) s,
    ];
    emit(
      WorkspaceSessionsState(
        sessions: remaining,
        activeIndex: remaining.indexOf(kept),
      ),
    );
  }

  // Closes everything. The empty state pops the workspace back to Home.
  void closeAll() {
    for (final session in state.sessions) {
      session.close();
    }
    emit(const WorkspaceSessionsState());
  }

  void next() {
    if (state.sessions.length < 2) return;
    setActive((state.activeIndex + 1) % state.sessions.length);
  }

  void previous() {
    if (state.sessions.length < 2) return;
    final length = state.sessions.length;
    setActive((state.activeIndex - 1 + length) % length);
  }

  @override
  Future<void> close() async {
    for (final session in state.sessions) {
      await session.close();
    }
    return super.close();
  }
}
