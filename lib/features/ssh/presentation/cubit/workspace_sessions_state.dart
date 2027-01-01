part of 'workspace_sessions_cubit.dart';

class WorkspaceSessionsState extends Equatable {
  final List<WorkspaceSession> sessions;
  final int activeIndex;

  final WorkspaceSession? beside;
  final bool besideOnLeft;

  const WorkspaceSessionsState({
    this.sessions = const [],
    this.activeIndex = 0,
    this.beside,
    this.besideOnLeft = false,
  });

  bool get isEmpty => sessions.isEmpty;

  bool get isSplit => beside != null;

  WorkspaceSession? get active =>
      activeIndex >= 0 && activeIndex < sessions.length
      ? sessions[activeIndex]
      : null;

  WorkspaceSession? get left => besideOnLeft ? beside : active;

  WorkspaceSession? get right => besideOnLeft ? active : beside;

  @override
  List<Object?> get props => [sessions, activeIndex, beside, besideOnLeft];
}
