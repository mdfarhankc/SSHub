part of 'update_cubit.dart';

sealed class UpdateState extends Equatable {
  const UpdateState();

  @override
  List<Object?> get props => [];
}

class UpdateIdle extends UpdateState {
  const UpdateIdle();
}

class UpdateChecking extends UpdateState {
  const UpdateChecking();
}

class UpdateLatest extends UpdateState {
  final String version;
  const UpdateLatest(this.version);

  @override
  List<Object?> get props => [version];
}

class UpdateFailed extends UpdateState {
  final String message;
  const UpdateFailed(this.message);

  @override
  List<Object?> get props => [message];
}

class UpdateAvailable extends UpdateState {
  final UpdateInfo info;
  final String? error;
  const UpdateAvailable(this.info, {this.error});

  @override
  List<Object?> get props => [info, error];
}

class UpdateDownloading extends UpdateState {
  final UpdateInfo info;
  final double progress;
  const UpdateDownloading(this.info, this.progress);

  @override
  List<Object?> get props => [info, progress];
}

class UpdateReady extends UpdateState {
  final UpdateInfo info;
  final File installer;
  final String? error;
  const UpdateReady(this.info, this.installer, {this.error});

  @override
  List<Object?> get props => [info, installer.path, error];
}
