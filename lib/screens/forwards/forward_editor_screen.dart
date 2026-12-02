import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/forward_rule.dart';
import '../../ssh/terminal_session.dart';

class ForwardEditorScreen extends StatefulWidget {
  const ForwardEditorScreen({super.key, required this.session, this.rule});
  final TerminalSession session;
  final ForwardRule? rule;

  @override
  State<ForwardEditorScreen> createState() => _ForwardEditorScreenState();
}

class _ForwardEditorScreenState extends State<ForwardEditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _bindHost;
  late final TextEditingController _bindPort;
  late final TextEditingController _targetHost;
  late final TextEditingController _targetPort;
  late ForwardType _type;
  bool _autoStart = false;
  bool _saving = false;

  bool get _isEditing => widget.rule != null;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    _type = rule?.type ?? ForwardType.local;
    _name = TextEditingController(text: rule?.name ?? '');
    _bindHost = TextEditingController(text: rule?.bindHost ?? '127.0.0.1');
    _bindPort = TextEditingController(text: (rule?.bindPort ?? 8080).toString());
    _targetHost = TextEditingController(text: rule?.targetHost ?? '127.0.0.1');
    _targetPort = TextEditingController(text: (rule?.targetPort ?? 5432).toString());
    _autoStart = rule?.autoStart ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _bindHost.dispose();
    _bindPort.dispose();
    _targetHost.dispose();
    _targetPort.dispose();
    super.dispose();
  }

  Future<void> _save({bool startNow = false}) async {
    final bindPort = int.tryParse(_bindPort.text.trim());
    final targetPort = int.tryParse(_targetPort.text.trim());
    if (bindPort == null || bindPort < 0 || bindPort > 65535) {
      showToast(context, 'Enter a valid bind port (0 for automatic)', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    if (_type != ForwardType.dynamic && (targetPort == null || targetPort < 1 || targetPort > 65535)) {
      showToast(context, 'Enter a valid target port', icon: Icons.info_outline_rounded, error: true);
      return;
    }
    setState(() => _saving = true);
    final app = context.read<AppState>();
    final name = _name.text.trim().isEmpty ? _defaultName(bindPort) : _name.text.trim();
    final rule = ForwardRule(
      id: widget.rule?.id ?? '',
      name: name,
      hostId: widget.session.host.id,
      type: _type,
      bindHost: _bindHost.text.trim().isEmpty ? '127.0.0.1' : _bindHost.text.trim(),
      bindPort: bindPort,
      targetHost: _targetHost.text.trim().isEmpty ? '127.0.0.1' : _targetHost.text.trim(),
      targetPort: targetPort ?? 0,
      autoStart: _autoStart,
      createdAt: widget.rule?.createdAt,
    ).copyWith();
    try {
      final saved = _isEditing ? rule : await app.addForward(rule);
      if (_isEditing) await app.updateForward(rule);
      if (startNow && widget.session.client != null) {
        try {
          await widget.session.requireForwardManager().start(saved);
        } catch (error) {
          if (mounted) showToast(context, 'Saved, but could not start: $error', icon: Icons.error_outline_rounded, error: true);
        }
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showToast(context, 'Could not save rule: $error', icon: Icons.error_outline_rounded, error: true);
      }
    }
  }

  String _defaultName(int port) => switch (_type) {
        ForwardType.local => 'Local $port',
        ForwardType.remote => 'Remote $port',
        ForwardType.dynamic => 'SOCKS5 $port',
      };

  Future<void> _delete() async {
    final rule = widget.rule;
    if (rule == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete rule?',
      message: '"${rule.name}" will be removed from this host.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await context.read<AppState>().deleteForward(rule.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final connected = widget.session.isConnected && !widget.session.isDemoSession;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: _isEditing ? 'Edit tunnel' : 'New tunnel',
              leading: const BackButtonCircle(),
              actions: [CompactButton(label: _saving ? 'Saving…' : 'Save', onPressed: _saving ? null : () => _save())],
            ),
            Expanded(
              child: ResponsivePage(
                maxWidth: 640,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppSegmented<ForwardType>(
                            values: ForwardType.values,
                            selected: _type,
                            labelBuilder: (type) => type.label,
                            onChanged: (value) => setState(() => _type = value),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            switch (_type) {
                              ForwardType.local => 'Listen on this device and deliver the connection to a host reachable from the server. This is ssh -L.',
                              ForwardType.remote => 'Listen on the server and deliver the connection to a host reachable from this device. This is ssh -R.',
                              ForwardType.dynamic => 'Start a SOCKS5 proxy on this device. Applications can route any traffic through the server.',
                            },
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.45, color: c.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SectionLabel(_type == ForwardType.dynamic ? 'Proxy' : 'Listen'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppTextField(
                            controller: _name,
                            label: 'Name',
                            hint: 'Postgres staging',
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 3,
                                child: AppTextField(
                                  controller: _bindHost,
                                  label: 'Bind address',
                                  hint: _type == ForwardType.remote ? '0.0.0.0' : '127.0.0.1',
                                  monospace: true,
                                  keyboardType: TextInputType.url,
                                  inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: AppTextField(
                                  controller: _bindPort,
                                  label: 'Port',
                                  hint: '8080',
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  helper: '0 = automatic',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_type != ForwardType.dynamic) ...[
                      const SizedBox(height: 18),
                      SectionLabel('Destination'),
                      AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: AppTextField(
                                controller: _targetHost,
                                label: _type == ForwardType.local ? 'Remote host' : 'Local host',
                                hint: '127.0.0.1',
                                monospace: true,
                                keyboardType: TextInputType.url,
                                inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppTextField(
                                controller: _targetPort,
                                label: 'Port',
                                hint: '5432',
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          AppSwitchRow(
                            title: 'Start with the session',
                            subtitle: 'Launch this tunnel automatically when connecting',
                            value: _autoStart,
                            onChanged: (value) => setState(() => _autoStart = value),
                            divider: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Save and start',
                      icon: Icons.play_arrow_rounded,
                      loading: _saving,
                      onPressed: connected ? () => _save(startNow: true) : null,
                    ),
                    if (!connected)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Connect the session to start tunnels.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, color: c.tertiaryText),
                        ),
                      ),
                    if (_isEditing) ...[
                      const SizedBox(height: 16),
                      SecondaryButton(label: 'Delete tunnel', icon: Icons.delete_outline_rounded, onPressed: _delete),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
