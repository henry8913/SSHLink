import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../ssh/terminal_session.dart';

class SessionHistoryScreen extends StatefulWidget {
  const SessionHistoryScreen({super.key, required this.session});

  final TerminalSession session;

  @override
  State<SessionHistoryScreen> createState() => _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends State<SessionHistoryScreen> {
  final ScrollController _scroll = ScrollController();
  final TextEditingController _search = TextEditingController();
  String? _text;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final text = await widget.session.captureHistory();
      if (mounted) setState(() => _text = text);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  String get _filtered {
    final text = _text ?? '';
    if (_query.trim().isEmpty) return text;
    final needle = _query.trim().toLowerCase();
    return text
        .split('\n')
        .where((line) => line.toLowerCase().contains(needle))
        .join('\n');
  }

  Future<void> _share() async {
    final text = _filtered;
    if (text.isEmpty) {
      showToast(context, 'Nothing to share', icon: Icons.info_outline_rounded);
      return;
    }
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: '${widget.session.host.displayName} history',
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppTopBar(
              title: 'Session history',
              subtitle: widget.session.host.displayName,
              leading: const BackButtonCircle(),
              actions: [
                CircleIconButton(
                  icon: Icons.copy_rounded,
                  size: 40,
                  tooltip: 'Copy history',
                  onPressed: _text == null
                      ? null
                      : () async {
                          await _copy(context, _filtered);
                        },
                ),
                const SizedBox(width: 8),
                CircleIconButton(
                  icon: Icons.ios_share_rounded,
                  size: 40,
                  tooltip: 'Share history',
                  onPressed: _text == null ? null : _share,
                ),
              ],
            ),
            Expanded(
              child: ResponsivePage(
                maxWidth: 980,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  children: [
                    AppTextField(
                      controller: _search,
                      label: 'Search history',
                      hint: 'error, npm, systemctl…',
                      prefixIcon: Icons.search_rounded,
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: _text == null
                          ? Center(
                              child: _error == null
                                  ? CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: c.brand,
                                    )
                                  : Text(
                                      _error!,
                                      style: TextStyle(color: c.danger),
                                    ),
                            )
                          : AppCard(
                              padding: const EdgeInsets.all(0),
                              child: Scrollbar(
                                controller: _scroll,
                                child: SingleChildScrollView(
                                  controller: _scroll,
                                  padding: const EdgeInsets.all(14),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: SelectableText(
                                      _filtered.isEmpty
                                          ? 'No matching lines.'
                                          : _filtered,
                                      style: TextStyle(
                                        fontFamily: 'Menlo',
                                        fontSize: 11.5,
                                        height: 1.45,
                                        color: c.primaryText,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _query.trim().isEmpty
                                ? 'Full tmux history, including lines scrolled off the screen.'
                                : 'Filtered view · ${_filtered.split('\n').length} lines',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 10.5,
                              color: c.tertiaryText,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _scroll.jumpTo(0),
                          child: const Text('Start'),
                        ),
                        TextButton(
                          onPressed: () {
                            if (_scroll.hasClients) {
                              _scroll.jumpTo(_scroll.position.maxScrollExtent);
                            }
                          },
                          child: const Text('Latest'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      showToast(context, 'Copied', icon: Icons.check_rounded);
    }
  }
}
