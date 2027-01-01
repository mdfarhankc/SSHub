import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sshub/core/auth/local_auth_service.dart';
import 'package:sshub/core/di/service_locator.dart';
import 'package:sshub/core/update/update_cubit.dart';
import 'package:sshub/core/update/update_service.dart';
import 'package:sshub/features/forwarding/domain/repositories/port_forward_repository.dart';
import 'package:sshub/features/forwarding/presentation/cubit/port_forward_cubit.dart';
import 'package:sshub/features/settings/domain/entities/app_settings.dart';
import 'package:sshub/features/settings/domain/repositories/backup_repository.dart';
import 'package:sshub/features/settings/domain/repositories/settings_repository.dart';
import 'package:sshub/features/settings/presentation/cubit/backup_cubit.dart';
import 'package:sshub/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:sshub/features/sftp/domain/usecases/open_sftp_session.dart';
import 'package:sshub/features/snippets/domain/repositories/snippet_repository.dart';
import 'package:sshub/features/snippets/presentation/bloc/snippet_list_bloc.dart';
import 'package:sshub/features/ssh/data/datasources/reachability_checker.dart';
import 'package:sshub/features/ssh/domain/repositories/ssh_repository.dart';
import 'package:sshub/features/ssh/domain/usecases/connect_to_server.dart';
import 'package:sshub/features/ssh/presentation/bloc/server_list_bloc.dart';
import 'package:sshub/features/ssh/presentation/cubit/hidden_servers_cubit.dart';
import 'package:sshub/features/ssh/presentation/cubit/workspace_sessions_cubit.dart';
import 'package:sshub/features/workflows/domain/repositories/workflow_repository.dart';
import 'package:sshub/features/workflows/presentation/bloc/workflow_list_bloc.dart';

class AppBlocProviders extends StatelessWidget {
  final Widget child;
  final AppSettings initialSettings;
  const AppBlocProviders({
    super.key,
    required this.child,
    required this.initialSettings,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              SettingsCubit(sl<SettingsRepository>(), initialSettings),
        ),
        BlocProvider(
          create: (_) => ServerListBloc(
            sl<SshRepository>(),
            checker: sl<ReachabilityChecker>(),
          )..add(ServerListLoaded()),
        ),
        BlocProvider(
          create: (_) =>
              SnippetListBloc(sl<SnippetRepository>())
                ..add(SnippetListLoaded()),
        ),
        BlocProvider(
          create: (_) =>
              WorkflowListBloc(sl<WorkflowRepository>())
                ..add(WorkflowListLoaded()),
        ),
        BlocProvider(
          create: (context) => BackupCubit(
            sl<BackupRepository>(),
            context.read<SettingsCubit>(),
          ),
        ),
        BlocProvider(
          create: (context) => WorkspaceSessionsCubit(
            sl<ConnectToServer>(),
            sl<OpenSftpSession>(),
            context.read<SettingsCubit>(),
          ),
        ),
        BlocProvider(
          create: (context) => PortForwardCubit(
            sl<PortForwardRepository>(),
            context.read<ServerListBloc>(),
          ),
        ),
        BlocProvider(create: (_) => HiddenServersCubit(sl<LocalAuthService>())),
        BlocProvider(
          create: (_) => UpdateCubit(
            sl<UpdateService>(),
            autoDownload: initialSettings.autoDownloadUpdates,
          ),
        ),
      ],
      child: child,
    );
  }
}
