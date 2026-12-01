import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';

import '../data/models/forward_rule.dart';

class ForwardManager extends ChangeNotifier {
  ForwardManager({required this.client});

  final SSHClient client;
  final Map<String, ForwardRuntime> _runtimes = <String, ForwardRuntime>{};

  List<ForwardRuntime> get runtimes => _runtimes.values.toList();

  ForwardRuntime? runtimeFor(String ruleId) => _runtimes[ruleId];

  bool isRunning(String ruleId) => _runtimes.containsKey(ruleId);

  Future<ForwardRuntime> start(ForwardRule rule, {void Function(String message)? onError}) async {
    if (_runtimes.containsKey(rule.id)) return _runtimes[rule.id]!;
    final runtime = ForwardRuntime(rule: rule);
    _runtimes[rule.id] = runtime;
    notifyListeners();
    try {
      switch (rule.type) {
        case ForwardType.local:
          await _startLocal(runtime);
        case ForwardType.remote:
          await _startRemote(runtime);
        case ForwardType.dynamic:
          await _startDynamic(runtime);
      }
      runtime.status = ForwardStatus(
        ruleId: rule.id,
        type: rule.type,
        bindHost: runtime.boundHost,
        boundPort: runtime.boundPort,
      );
      runtime.notify();
      notifyListeners();
      return runtime;
    } catch (error) {
      runtime.error = _describe(error);
      _runtimes.remove(rule.id);
      notifyListeners();
      onError?.call(runtime.error!);
      rethrow;
    }
  }

  Future<void> _startLocal(ForwardRuntime runtime) async {
    final rule = runtime.rule;
    final server = await ServerSocket.bind(
      rule.bindHost.isEmpty ? '127.0.0.1' : rule.bindHost,
      rule.bindPort,
      shared: false,
    );
    runtime.localServer = server;
    runtime.boundHost = rule.bindHost.isEmpty ? '127.0.0.1' : rule.bindHost;
    runtime.boundPort = server.port;
    server.listen((socket) => _bridgeLocal(runtime, socket));
  }

  Future<void> _bridgeLocal(ForwardRuntime runtime, Socket socket) async {
    final rule = runtime.rule;
    runtime.connections++;
    runtime.notify();
    SSHForwardChannel? channel;
    try {
      channel = await client.forwardLocal(
        rule.targetHost,
        rule.targetPort,
        localHost: socket.remoteAddress.address,
        localPort: socket.remotePort,
      );
      runtime.activeChannels++;
      socket.listen(
        (data) {
          runtime.bytes += data.length;
          channel?.sink.add(data);
          runtime.notify();
        },
        onError: (_) => channel?.destroy(),
        onDone: () => channel?.close(),
        cancelOnError: true,
      );
      channel.stream.listen(
        socket.add,
        onError: (_) => socket.destroy(),
        onDone: () {
          runtime.activeChannels = (runtime.activeChannels - 1).clamp(0, 1 << 30);
          socket.destroy();
          runtime.notify();
        },
        cancelOnError: true,
      );
    } catch (error) {
      runtime.error = _describe(error);
      runtime.notify();
      socket.destroy();
    }
  }

  Future<void> _startRemote(ForwardRuntime runtime) async {
    final rule = runtime.rule;
    final forward = await client.forwardRemote(
      host: rule.bindHost,
      port: rule.bindPort,
    );
    if (forward == null) {
      throw StateError('The server refused the remote forwarding request.');
    }
    runtime.remoteForward = forward;
    runtime.boundHost = forward.host;
    runtime.boundPort = forward.port;
    runtime.remoteSubscription = forward.connections.listen((channel) => _bridgeRemote(runtime, channel));
  }

  Future<void> _bridgeRemote(ForwardRuntime runtime, SSHForwardChannel channel) async {
    final rule = runtime.rule;
    runtime.connections++;
    runtime.activeChannels++;
    runtime.notify();
    Socket? socket;
    try {
      socket = await Socket.connect(rule.targetHost, rule.targetPort, timeout: const Duration(seconds: 10));
      socket.listen(
        (data) {
          runtime.bytes += data.length;
          channel.sink.add(data);
          runtime.notify();
        },
        onError: (_) => channel.destroy(),
        onDone: () => channel.close(),
        cancelOnError: true,
      );
      channel.stream.listen(
        socket.add,
        onError: (_) => socket?.destroy(),
        onDone: () {
          runtime.activeChannels = (runtime.activeChannels - 1).clamp(0, 1 << 30);
          socket?.destroy();
          runtime.notify();
        },
        cancelOnError: true,
      );
    } catch (error) {
      runtime.error = 'Could not reach ${rule.targetHost}:${rule.targetPort} — ${_describe(error)}';
      channel.destroy();
      runtime.notify();
    }
  }

  Future<void> _startDynamic(ForwardRuntime runtime) async {
    final rule = runtime.rule;
    final forward = await client.forwardDynamic(
      bindHost: rule.bindHost.isEmpty ? '127.0.0.1' : rule.bindHost,
      bindPort: rule.bindPort,
    );
    runtime.dynamic = forward;
    runtime.boundHost = forward.host;
    runtime.boundPort = forward.port;
  }

  Future<void> stop(String ruleId) async {
    final runtime = _runtimes.remove(ruleId);
    if (runtime == null) return;
    notifyListeners();
    await runtime.stop();
  }

  Future<void> stopAll() async {
    final all = _runtimes.values.toList();
    _runtimes.clear();
    notifyListeners();
    await Future.wait(all.map((runtime) => runtime.stop()));
  }

  @override
  void dispose() {
    unawaited(stopAll());
    super.dispose();
  }

  static String _describe(Object error) {
    final text = error.toString();
    if (text.length > 220) return '${text.substring(0, 220)}…';
    return text;
  }
}

class ForwardRuntime {
  ForwardRuntime({required this.rule});

  final ForwardRule rule;
  ServerSocket? localServer;
  SSHRemoteForward? remoteForward;
  SSHDynamicForward? dynamic;
  StreamSubscription<SSHForwardChannel>? remoteSubscription;
  ForwardStatus? status;
  String? error;
  String boundHost = '127.0.0.1';
  int boundPort = 0;
  int connections = 0;
  int activeChannels = 0;
  int bytes = 0;

  final _listeners = <VoidCallback>[];

  void addListener(VoidCallback listener) => _listeners.add(listener);
  void removeListener(VoidCallback listener) => _listeners.remove(listener);
  void notify() {
    for (final listener in List<VoidCallback>.from(_listeners)) {
      listener();
    }
  }

  bool get isRunning => localServer != null || remoteForward != null || dynamic != null;

  Future<void> stop() async {
    await localServer?.close();
    localServer = null;
    await remoteSubscription?.cancel();
    remoteSubscription = null;
    remoteForward?.close();
    remoteForward = null;
    await dynamic?.close();
    dynamic = null;
    notify();
  }
}
