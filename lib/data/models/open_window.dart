/// A terminal tab that should be restored on the next launch.
///
/// [hostId] identifies the server, [windowId] is stable for the lifetime of the
/// tab and [shell] is the tmux session attached to it. Keeping one tmux session
/// per window is what makes "New window" a separate persistent shell instead of
/// a second view of the same one.
class OpenWindow {
  const OpenWindow({
    required this.windowId,
    required this.hostId,
    required this.shell,
    this.isDemo = false,
    this.persistent = false,
  });

  final String windowId;
  final String hostId;
  final String shell;
  final bool isDemo;
  final bool persistent;

  OpenWindow copyWith({String? shell, bool? persistent}) => OpenWindow(
    windowId: windowId,
    hostId: hostId,
    shell: shell ?? this.shell,
    isDemo: isDemo,
    persistent: persistent ?? this.persistent,
  );

  Map<String, dynamic> toJson() => {
    'windowId': windowId,
    'hostId': hostId,
    'shell': shell,
    'isDemo': isDemo,
    'persistent': persistent,
  };

  factory OpenWindow.fromJson(Map<String, dynamic> json) => OpenWindow(
    windowId:
        json['windowId'] is String && (json['windowId'] as String).isNotEmpty
        ? json['windowId'] as String
        : 'window_${DateTime.now().microsecondsSinceEpoch}_${json.hashCode}',
    hostId: json['hostId'] is String ? json['hostId'] as String : '',
    shell: json['shell'] is String && (json['shell'] as String).isNotEmpty
        ? json['shell'] as String
        : 'sshlink',
    isDemo: json['isDemo'] == true || json['hostId'] == 'demo',
    persistent: json['persistent'] == true,
  );
}
