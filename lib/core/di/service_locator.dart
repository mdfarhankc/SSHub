import 'package:get_it/get_it.dart';
import 'package:sshub/core/auth/local_auth_service.dart';
import 'package:sshub/core/update/update_service.dart';
import 'package:sshub/features/forwarding/data/repositories/port_forward_repository_impl.dart';
import 'package:sshub/features/forwarding/domain/repositories/port_forward_repository.dart';
import 'package:sshub/features/settings/data/datasources/settings_datasource.dart';
import 'package:sshub/features/settings/data/datasources/settings_local_datasource.dart';
import 'package:sshub/features/settings/data/repositories/backup_repository_impl.dart';
import 'package:sshub/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:sshub/features/settings/domain/repositories/backup_repository.dart';
import 'package:sshub/features/settings/domain/repositories/settings_repository.dart';
import 'package:sshub/features/sftp/data/repositories/sftp_repository_impl.dart';
import 'package:sshub/features/sftp/domain/repositories/sftp_repository.dart';
import 'package:sshub/features/sftp/domain/usecases/open_sftp_session.dart';
import 'package:sshub/features/snippets/data/datasources/snippet_datasource.dart';
import 'package:sshub/features/snippets/data/datasources/snippet_local_datasource.dart';
import 'package:sshub/features/snippets/data/repositories/snippet_repository_impl.dart';
import 'package:sshub/features/snippets/domain/repositories/snippet_repository.dart';
import 'package:sshub/features/ssh/data/datasources/known_hosts_datasource.dart';
import 'package:sshub/features/ssh/data/datasources/known_hosts_local_datasource.dart';
import 'package:sshub/features/ssh/data/datasources/reachability_checker.dart';
import 'package:sshub/features/ssh/data/datasources/server_datasource.dart';
import 'package:sshub/features/ssh/data/datasources/server_local_datasource.dart';
import 'package:sshub/features/ssh/data/datasources/ssh_client_factory.dart';
import 'package:sshub/features/ssh/data/datasources/ssh_config_reader.dart';
import 'package:sshub/features/ssh/data/datasources/ssh_connection_pool.dart';
import 'package:sshub/features/ssh/data/repositories/ssh_connection_repository_impl.dart';
import 'package:sshub/features/ssh/data/repositories/ssh_repository_impl.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_connection_repository.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_repository.dart';
import 'package:sshub/features/ssh/domain/services/login_prompter.dart';
import 'package:sshub/features/ssh/domain/usecases/connect_to_server.dart';
import 'package:sshub/features/ssh/presentation/services/dialog_login_prompter.dart';
import 'package:sshub/features/workflows/data/datasources/workflow_datasource.dart';
import 'package:sshub/features/workflows/data/datasources/workflow_local_datasource.dart';
import 'package:sshub/features/workflows/data/repositories/workflow_repository_impl.dart';
import 'package:sshub/features/workflows/domain/repositories/workflow_repository.dart';

final sl = GetIt.instance;

void setupLocator() {
  // Datasources
  sl.registerLazySingleton<ServerDatasource>(
    () => const ServerLocalDatasource(),
  );
  sl.registerLazySingleton<SettingsDatasource>(() => SettingsLocalDatasource());
  sl.registerLazySingleton<KnownHostsDatasource>(
    () => const KnownHostsLocalDatasource(),
  );
  sl.registerLazySingleton<SnippetDatasource>(
    () => const SnippetLocalDatasource(),
  );
  sl.registerLazySingleton<WorkflowDatasource>(
    () => const WorkflowLocalDatasource(),
  );
  sl.registerLazySingleton<ReachabilityChecker>(
    () => const ReachabilityChecker(),
  );
  sl.registerLazySingleton<SshConfigReader>(() => SshConfigReader());
  sl.registerLazySingleton<LoginPrompter>(() => DialogLoginPrompter());
  sl.registerLazySingleton<SshClientFactory>(
    () => SshClientFactory(sl(), sl()),
  );
  sl.registerLazySingleton<SshConnectionPool>(() => SshConnectionPool(sl()));

  // Repositories
  sl.registerLazySingleton<SshRepository>(() => SshRepositoryImpl(sl()));
  sl.registerLazySingleton<SettingsRepository>(
    () => SettingsRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<SshConnectionRepository>(
    () => SshConnectionRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<SnippetRepository>(
    () => SnippetRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<WorkflowRepository>(
    () => WorkflowRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<BackupRepository>(
    () => BackupRepositoryImpl(sl(), sl(), sl(), sl()),
  );
  sl.registerLazySingleton<SftpRepository>(() => SftpRepositoryImpl(sl()));
  sl.registerLazySingleton<PortForwardRepository>(
    () => PortForwardRepositoryImpl(sl()),
  );

  // Services
  sl.registerLazySingleton<LocalAuthService>(() => LocalAuthService());
  sl.registerLazySingleton<UpdateService>(() => UpdateService());

  // Usecases
  sl.registerLazySingleton<ConnectToServer>(() => ConnectToServer(sl()));
  sl.registerLazySingleton<OpenSftpSession>(() => OpenSftpSession(sl()));
}
