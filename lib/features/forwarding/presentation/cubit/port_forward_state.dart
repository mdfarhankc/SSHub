part of 'port_forward_cubit.dart';

enum PortForwardPhase { off, starting, on, reconnecting }

class PortForwardStatus extends Equatable {
  final String serverId;
  final PortForwardPhase phase;
  final String? message;

  const PortForwardStatus({
    required this.serverId,
    required this.phase,
    this.message,
  });

  bool get isActive => phase != PortForwardPhase.off;

  @override
  List<Object?> get props => [serverId, phase, message];
}

class PortForwardState extends Equatable {
  final Map<String, PortForwardStatus> statuses;
  const PortForwardState([this.statuses = const {}]);

  int activeCount(String serverId) =>
      statuses.values.where((s) => s.serverId == serverId && s.isActive).length;

  @override
  List<Object?> get props => [statuses];
}
