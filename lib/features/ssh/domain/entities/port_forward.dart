import 'package:equatable/equatable.dart';

class PortForward extends Equatable {
  final String id;
  final String name;
  final int localPort;
  final String remoteHost;
  final int remotePort;

  const PortForward({
    required this.id,
    required this.name,
    required this.localPort,
    required this.remoteHost,
    required this.remotePort,
  });

  String get localAddress => "localhost:$localPort";

  String get remoteAddress => remoteHost.contains(':')
      ? "[$remoteHost]:$remotePort"
      : "$remoteHost:$remotePort";

  factory PortForward.fromJson(Map<String, dynamic> json) => PortForward(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    localPort: json['localPort'] as int,
    remoteHost: json['remoteHost'] as String,
    remotePort: json['remotePort'] as int,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'localPort': localPort,
    'remoteHost': remoteHost,
    'remotePort': remotePort,
  };

  @override
  List<Object?> get props => [id, name, localPort, remoteHost, remotePort];
}
