import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:xterm/xterm.dart' hide CursorStyle;

import '../../core/fonts/font_catalog.dart';
import '../../core/theme/app_colors.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/pro/pro_gate.dart';
import '../../platform/native_edit_menu.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/terminal_themes.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';
import '../../data/app_state.dart';
import '../../data/models/app_settings.dart';
import '../../ssh/session_manager.dart';
import '../../ssh/remote_file_system.dart';
import '../../ssh/terminal_session.dart';
import '../dashboard/dashboard_screen.dart';
import '../forwards/forwards_screen.dart';
import '../hosts/connection_info_sheet.dart';
import '../hosts/host_editor_screen.dart';
import '../sftp/sftp_screen.dart';
import '../settings/custom_theme_screen.dart';
import '../settings/settings_screen.dart';
import '../tools/multi_exec_screen.dart';
import 'ai_command_sheet.dart';
import 'attach_sheet.dart';
import 'extended_keys_sheet.dart';
import 'session_history_screen.dart';
import 'quick_command_sheets.dart';
import 'session_tools_sheet.dart';
import 'terminal_ai_bar.dart';
import 'terminal_key_bar.dart';
import 'terminal_suggestion_bar.dart';
import 'tmux_sessions_sheet.dart';

class TerminalScreen extends StatefulWidget {
  const TerminalScreen({super.key, required this.session});
  final TerminalSession session;

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  late TerminalSession _session;
  final FocusNode _focusNode = FocusNode();
  final ScrollController _terminalScroll = ScrollController();
  final GlobalKey _terminalAreaKey = GlobalKey();
  final GlobalKey<TerminalViewState> _terminalViewKey = GlobalKey<TerminalViewState>();
  bool _keyBarVisible = true;
  bool _hadSelection = false;
  // The native edit-menu overlay can block touches if iOS fails to present
  // or dismiss it. Keep the in-app bar as the reliable default; the native
  // path remains available behind this flag for future testing.
  bool _nativeSelectionMenu = false;
  Timer? _longPressTimer;
  Timer? _selectionRefresh;
  Offset? _longPressPoint;
  Timer? _ticker;

  // Fallback for full-screen TUIs (htop, ...) that do not enable
  // mouse capture: translate touch drags and wheel events into PageUp/PageDown.
  static const double _tuiPageStep = 56;
  static const double _tuiWheelStep = 24;
  double _tuiDrag = 0;
  double _historyDrag = 0;
  bool _historyMode = false;
  bool _atHistoryTop = false;
  double _tuiWheel = 0;
  int _tuiPointers = 0;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _session.onMetaChord = _handleMetaChord;
    _session.terminal.onPrivateOSC = _handlePrivateOsc;
    _session.terminalController.addListener(_onSelectionChanged);
    _session.terminal.addListener(_onTerminalContentChanged);
    _terminalScroll.addListener(_onTerminalScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
    _ticker = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _selectionRefresh?.cancel();
    _longPressTimer?.cancel();
    _session.terminalController.removeListener(_onSelectionChanged);
    _session.terminal.removeListener(_onTerminalContentChanged);
    _terminalScroll.removeListener(_onTerminalScroll);
    _session.onMetaChord = null;
    _session.terminal.onPrivateOSC = null;
    _ticker?.cancel();
    _terminalScroll.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _shouldPageScroll(Terminal terminal) {
    // Only full-screen TUIs own the screen. A normal shell must keep local
    // scrollback: translating a drag into PgUp/PgDn there recalls history
    // instead of scrolling, which is what made the buffer impossible to read.
    return terminal.isUsingAltBuffer;
  }

  void _onTuiPointerDown(PointerDownEvent event) {
    _tuiPointers++;
    _tuiDrag = 0;
    _historyDrag = 0;
    _tuiWheel = 0;
    _longPressTimer?.cancel();
    _longPressPoint = event.position;
    // A long press on an empty cell has no word to select, so offer Paste and
    // Select All there, like the system menu in a text field.
    if (Platform.isIOS && _nativeSelectionMenu) {
      _longPressTimer = Timer(const Duration(milliseconds: 560), () {
        final point = _longPressPoint;
        if (point == null || _session.terminalController.selection != null) return;
        _showNativeMenuAt(point, hasSelection: false);
      });
    }
  }

  void _onTuiPointerUp(PointerEvent event) {
    if (_tuiPointers > 0) _tuiPointers--;
    _tuiDrag = 0;
    _historyDrag = 0;
    _longPressTimer?.cancel();
    _showNativeSelectionMenu();
  }

  void _onTuiPointerMove(PointerMoveEvent event) {
    if (_longPressPoint != null && (event.position - _longPressPoint!).distance > 12) {
      _longPressTimer?.cancel();
    }
    if (event.kind != PointerDeviceKind.touch || _tuiPointers != 1) return;
    if (_session.terminalController.selection != null) return;

    if (_historyMode) {
      _historyDrag += event.delta.dy;
      while (_historyDrag.abs() >= 26) {
        final up = _historyDrag < 0;
        _session.sendKeyBarKey(up ? 'up' : 'down');
        _historyDrag += up ? 26 : -26;
      }
      // Keep the prompt at the bottom: history navigation must not turn into
      // a local scrollback drag.
      if (_terminalScroll.hasClients) {
        _terminalScroll.jumpTo(_terminalScroll.position.maxScrollExtent);
      }
      return;
    }

    if (!_shouldPageScroll(_session.terminal)) return;
    final step = _tuiStep(touch: true);
    _tuiDrag += event.delta.dy;
    while (_tuiDrag.abs() >= step) {
      final scrollDown = _tuiDrag < 0;
      _sendTuiScroll(scrollDown, event.localPosition);
      _tuiDrag += scrollDown ? step : -step;
    }
  }

  /// Sends a wheel event first, so tmux (with mouse mode) and mouse-aware TUIs
  /// scroll their own history. Less/htop without mouse support still get the
  /// old PageUp/PageDown fallback.
  void _sendTuiScroll(bool down, Offset position) {
    final view = _terminalViewKey.currentState;
    final render = view?.renderTerminal;
    final handled = render?.mouseEvent(
          down ? TerminalMouseButton.wheelDown : TerminalMouseButton.wheelUp,
          TerminalMouseButtonState.down,
          position,
        ) ??
        false;
    if (!handled) _sendTuiStep(down);
  }

  void _onTuiPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) _pageTui(event.scrollDelta.dy, event.localPosition);
  }

  void _onTuiPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    _pageTui(event.panDelta.dy, event.localPosition);
  }

  double _tuiStep({required bool touch}) {
    if (_session.usesTuiLineScroll) return touch ? 14 : 8;
    return touch ? _tuiPageStep : _tuiWheelStep;
  }

  void _sendTuiStep(bool down) {
    if (_session.usesTuiLineScroll) {
      _session.sendTuiLineScroll(down: down);
    } else {
      _session.sendKeyBarKey(down ? 'pgdn' : 'pgup');
    }
  }

  void _pageTui(double delta, Offset position) {
    if (delta == 0 || !_shouldPageScroll(_session.terminal)) return;
    final step = _tuiStep(touch: false);
    _tuiWheel += delta;
    while (_tuiWheel.abs() >= step) {
      final scrollDown = _tuiWheel > 0;
      _sendTuiScroll(scrollDown, position);
      _tuiWheel += scrollDown ? -step : step;
    }
  }

  void _switchTo(TerminalSession session) {
    _session.terminalController.removeListener(_onSelectionChanged);
    _session.terminal.removeListener(_onTerminalContentChanged);
    _terminalScroll.removeListener(_onTerminalScroll);
    _session.onMetaChord = null;
    _session.terminal.onPrivateOSC = null;
    _session.ctrlActive = false;
    _session.altActive = false;
    _session.shiftActive = false;
    _session.metaActive = false;
    setState(() {
      _session = session;
      _atHistoryTop = false;
    });
    _terminalScroll.addListener(_onTerminalScroll);
    _session.onMetaChord = _handleMetaChord;
    _session.terminal.onPrivateOSC = _handlePrivateOsc;
    _session.terminalController.addListener(_onSelectionChanged);
    _session.terminal.addListener(_onTerminalContentChanged);
    _hadSelection = _session.terminalController.selection != null;
    context.read<SessionManager>().activate(session.id);
    _focusNode.requestFocus();
  }

  /// Answers the OSC colour queries that TUI apps use to detect whether the
  /// terminal is light or dark. This is what makes `system` themes in tools
  /// like Neovim or htop match the SSHLink palette.
  void _handlePrivateOsc(String code, List<String> args) {
    if (args.length != 1 || args.first != '?') return;
    final palette = TerminalPalette.resolve(_session.paletteId, Theme.of(context).brightness);
    final response = TerminalPalette.oscColorReply(code, palette.theme);
    if (response == null) return;
    _session.sendTerminalReply(response);
  }

  /// Selection handles and the copy bar drawn over the terminal, so selecting
  /// text feels like native text on iOS instead of a hidden terminal feature.
  List<Widget> _selectionOverlay(TerminalTheme theme) {
    final selection = _session.terminalController.selection;
    if (selection == null) return const [];
    final view = _terminalViewKey.currentState;
    final area = _terminalAreaKey.currentContext?.findRenderObject();
    if (view == null || area is! RenderBox || !area.hasSize) return const [];
    final render = view.renderTerminal;
    if (!render.hasSize) return const [];

    final range = selection.normalized;
    Offset positionOf(CellOffset cell) {
      final global = render.localToGlobal(render.getOffset(cell));
      return area.globalToLocal(global);
    }

    final start = positionOf(range.begin);
    final end = positionOf(range.end);
    return _selectionWidgets(theme, start, end, render.lineHeight, area.size, showBar: true);
  }

  List<Widget> _selectionWidgets(
    TerminalTheme theme,
    Offset start,
    Offset end,
    double lineHeight,
    Size areaSize, {
    required bool showBar,
  }) {
    final below = start.dy < 58;
    final top = below
        ? (start.dy + lineHeight + 8).clamp(4.0, (areaSize.height - 54).clamp(4.0, double.infinity))
        : (start.dy - 52).clamp(4.0, (areaSize.height - 54).clamp(4.0, double.infinity));
    final handles = <Widget>[
      _handle(isStart: true, position: Offset(start.dx, start.dy + lineHeight - 2), theme: theme),
      _handle(isStart: false, position: Offset(end.dx, end.dy + lineHeight - 2), theme: theme),
    ];
    if (!showBar) return handles;
    return [
      Positioned(
        top: top,
        left: 0,
        right: 0,
        child: Center(
          child: Material(
            color: theme.background.withValues(alpha: 0.98),
            elevation: 12,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.foreground.withValues(alpha: 0.14)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SelectionAction(icon: Icons.copy_rounded, label: 'Copy', foreground: theme.foreground, onTap: _copySelection),
                  _SelectionAction(icon: Icons.paste_rounded, label: 'Paste', foreground: theme.foreground, onTap: _pasteClipboard),
                  _SelectionAction(icon: Icons.select_all_rounded, label: 'Select All', foreground: theme.foreground, onTap: _selectAllText),
                  Container(width: 1, height: 30, color: theme.foreground.withValues(alpha: 0.12)),
                  _SelectionAction(icon: Icons.auto_awesome_rounded, label: 'AI', foreground: theme.foreground, onTap: _askAiAboutSelection),
                ],
              ),
            ),
          ),
        ),
      ),
      ...handles,
    ];
  }

  Widget _handle({required bool isStart, required Offset position, required TerminalTheme theme}) {
    return Positioned(
      left: position.dx - 8,
      top: position.dy - 8,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) => _dragSelectionHandle(isStart, details.globalPosition),
        onPanEnd: (_) => _showNativeSelectionMenu(),
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: const Color(0xFF0A84FF),
            shape: BoxShape.circle,
            border: Border.all(color: theme.background, width: 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 5)],
          ),
        ),
      ),
    );
  }

  void _dragSelectionHandle(bool isStart, Offset globalPosition) {
    final view = _terminalViewKey.currentState;
    final selection = _session.terminalController.selection;
    if (view == null || selection == null) return;
    final render = view.renderTerminal;
    final fixed = isStart ? selection.normalized.end : selection.normalized.begin;
    final cell = render.getCellOffset(render.globalToLocal(globalPosition));
    var begin = isStart ? cell : fixed;
    var end = isStart ? fixed : cell;
    if (end.isBefore(begin)) {
      final swap = begin;
      begin = end;
      end = swap;
    }
    final buffer = _session.terminal.buffer;
    _session.terminalController.setSelection(
      buffer.createAnchorFromOffset(begin),
      buffer.createAnchorFromOffset(end),
      mode: SelectionMode.line,
    );
  }

  Future<void> _askAiAboutSelection() async {
    final selection = _session.terminalController.selection;
    final text = selection == null ? '' : _session.terminal.buffer.getText(selection).trim();
    final prompt = text.isEmpty ? '' : 'Generate a shell command for: $text';
    await showAiCommandSheet(
      context,
      _session,
      initialPrompt: prompt,
      autoGenerate: prompt.isNotEmpty,
    );
    if (mounted) _focusNode.requestFocus();
  }

  Future<void> _showNativeSelectionMenu() async {
    if (!_nativeSelectionMenu || !Platform.isIOS) return;
    final selection = _session.terminalController.selection;
    if (selection == null) return;
    final view = _terminalViewKey.currentState;
    final area = _terminalAreaKey.currentContext?.findRenderObject();
    if (view == null || area is! RenderBox || !area.hasSize || !view.renderTerminal.hasSize) return;
    final render = view.renderTerminal;
    final anchor = render.localToGlobal(render.getOffset(selection.normalized.begin));
    await _showNativeMenuAt(anchor, hasSelection: true);
  }

  Future<void> _showNativeMenuAt(Offset anchor, {required bool hasSelection}) async {
    final selection = _session.terminalController.selection;
    final selectedText = selection == null ? null : _session.terminal.buffer.getText(selection);
    final result = await NativeEditMenu.show(
      position: anchor,
      hasSelection: hasSelection,
      selectionText: selectedText,
    );
    if (!mounted) return;
    if (result == null) {
      setState(() => _nativeSelectionMenu = false);
      return;
    }
    switch (result.action) {
      case 'copy':
        await _copySelection();
      case 'selectAll':
        _selectAllText();
        await Future<void>.delayed(const Duration(milliseconds: 220));
        await _showNativeSelectionMenu();
      case 'paste':
        final text = result.text;
        if (text != null && text.isNotEmpty) {
          _session.terminal.paste(text);
          _focusNode.requestFocus();
          if (mounted) showToast(context, 'Pasted', icon: Icons.paste_rounded);
        }
    }
  }

  void _onTerminalScroll() {
    if (!_terminalScroll.hasClients) return;
    final atTop = _terminalScroll.position.maxScrollExtent > 0 && _terminalScroll.position.pixels <= 1;
    if (atTop != _atHistoryTop) setState(() => _atHistoryTop = atTop);
  }

  void _onTerminalContentChanged() {
    // A running TUI can redraw the buffer continuously. Rebuilding the whole
    // terminal screen on every output chunk made selection feel frozen, so
    // coalesce handle refreshes instead.
    if (_session.terminalController.selection == null) return;
    _selectionRefresh?.cancel();
    _selectionRefresh = Timer(const Duration(milliseconds: 80), () {
      if (mounted) setState(() {});
    });
  }

  void _onSelectionChanged() {
    final has = _session.terminalController.selection != null;
    if (has && !_hadSelection && context.read<AppState>().settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _hadSelection = has;
    if (mounted) setState(() {});
  }

  void _selectAllText() {
    final terminal = _session.terminal;
    final first = terminal.buffer.height - terminal.viewHeight;
    _session.terminalController.setSelection(
      terminal.buffer.createAnchor(0, first < 0 ? 0 : first),
      terminal.buffer.createAnchor(terminal.viewWidth, terminal.buffer.height - 1),
      mode: SelectionMode.line,
    );
  }

  Future<void> _copySelection() async {
    final selection = _session.terminalController.selection;
    if (selection == null) return;
    final text = _session.terminal.buffer.getText(selection);
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    _session.terminalController.clearSelection();
    if (mounted) {
      showToast(
        context,
        'Copied ${text.length} characters',
        icon: Icons.copy_rounded,
      );
    }
  }

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) {
      if (mounted) showToast(context, 'Clipboard is empty', icon: Icons.content_paste_off_rounded, error: true);
      return;
    }
    _session.terminal.paste(text);
    _focusNode.requestFocus();
    if (mounted) showToast(context, 'Pasted', icon: Icons.paste_rounded);
  }

  Future<void> _showTerminalTips() async {
    await showAppSheet<void>(
      context,
      expand: true,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: 'Terminal tips', onClose: () => Navigator.pop(sheetContext)),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: const [
                SectionLabel('Typing'),
                _TipRow(icon: Icons.touch_app_outlined, text: 'Tap the terminal to type with the system keyboard. The key bar above the keyboard has Esc, Tab, Ctrl, Alt, arrows and Enter.'),
                _TipRow(icon: Icons.keyboard_alt_outlined, text: 'Use the sticky modifiers in the key bar for shortcuts like Ctrl+C, Ctrl+D or Alt+arrow.'),
                _TipRow(icon: Icons.exit_to_app_rounded, text: 'If a command opens a pager (the “Lines … (END)” screen), press q to exit. Add q to the key bar in Settings → Terminal → Key bar.'),
                _TipRow(icon: Icons.history_rounded, text: 'Swipe normally to scroll the buffer. Tap the clock icon in the key bar to switch to history mode: swipe up/down to recall previous commands, then tap it again to go back to scrolling.'),
                _TipRow(icon: Icons.keyboard_rounded, text: 'Scrolling never opens the keyboard. Tap the keyboard icon in the key bar to type, or tap a text field.'),
                SectionLabel('Select and copy'),
                _TipRow(icon: Icons.text_fields_rounded, text: 'Long-press a word to select it. Drag the blue handles to extend the selection.'),
                _TipRow(icon: Icons.content_copy_rounded, text: 'The selection bar offers Copy, Paste, Select All and AI. Copy also works from the clipboard button at the top.'),
                _TipRow(icon: Icons.content_paste_rounded, text: 'Tap the clipboard icon at the top to paste immediately; hold it for copy and select-all.'),
                SectionLabel('AI commands'),
                _TipRow(icon: Icons.auto_awesome_rounded, text: 'Type what you need in the AI bar above the keyboard and tap AI. The command appears in the bar, not in a separate screen.'),
                _TipRow(icon: Icons.keyboard_return_rounded, text: 'Tap the return icon to insert the generated command at the prompt. Nothing runs until you press Return.'),
                _TipRow(icon: Icons.bookmark_add_outlined, text: 'Tap the bookmark to save the generated command as a snippet with the fields already filled in.'),
                _TipRow(icon: Icons.tune_rounded, text: 'Disable the AI bar in Settings → Terminal → Assistance or Settings → AI commands. Bring your own API key; no terminal output is sent.'),
                SectionLabel('Attachments'),
                _TipRow(icon: Icons.attach_file_rounded, text: 'The paperclip opens Camera, Photos and Files. The uploaded path is inserted in the prompt, ready to use.'),
                SectionLabel('Suggestions'),
                _TipRow(icon: Icons.auto_fix_high_rounded, text: 'While you type, suggestions from history, snippets, the command library and the server appear above the keyboard. Tap one to complete it.'),
                _TipRow(icon: Icons.lock_outline_rounded, text: 'Suggestions are local: no AI and no network. Hide them in Settings → Terminal → Assistance.'),
                SectionLabel('Sessions'),
                _TipRow(icon: Icons.layers_outlined, text: 'SSHLink sets up tmux automatically. After a reconnect you return to the same shell, with running commands still there.'),
                _TipRow(icon: Icons.dns_outlined, text: 'The … menu → tmux sessions lists, attaches, creates and kills remote tmux sessions (Pro).'),
                _TipRow(icon: Icons.restart_alt_rounded, text: 'Open tabs are saved. When the app reopens, the last hosts are restored and reconnected automatically.'),
                SectionLabel('Look and feel'),
                _TipRow(icon: Icons.palette_outlined, text: 'Settings → Terminal lets you choose a theme, five programming fonts, or import your own font.'),
                _TipRow(icon: Icons.gradient_outlined, text: 'Custom theme: edit every colour with a live preview, then apply it to all hosts or only the ones you choose. Each host can keep a different theme.'),
                _TipRow(icon: Icons.font_download_outlined, text: 'Import a .ttf or .otf from Files and use it in the terminal immediately.'),
                SectionLabel('Files and network'),
                _TipRow(icon: Icons.folder_open_rounded, text: 'The folder icon opens SFTP: browse, preview, upload, download, rename and delete files.'),
                _TipRow(icon: Icons.alt_route_rounded, text: 'Port forwarding supports local, remote and SOCKS5 tunnels, with live counters.'),
                SectionLabel('Privacy'),
                _TipRow(icon: Icons.lock_rounded, text: 'Face ID, Touch ID or a PIN lock the app. The vault is encrypted on device; there is no account and no cloud.'),
                _TipRow(icon: Icons.notifications_active_outlined, text: 'Session notifications remind you when a host is still open. The demo counts too: leave the app with Demo sandbox open and you get the same notification as a real host. Check the permission in Settings → Security.'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Opens the copy/paste actions from the terminal header, where they are
  /// always visible on a phone.
  Future<void> _showClipboard() async {
    final session = _session;
    final selection = session.terminalController.selection;
    await showActionSheet(
      context,
      title: 'Clipboard',
      subtitle: selection == null ? 'Select text in the terminal to copy it' : 'Text is selected',
      actions: [
        ActionSheetItem(
          label: selection == null ? 'Copy visible screen' : 'Copy selection',
          icon: Icons.copy_rounded,
          onTap: () async {
            final text = selection == null ? session.terminal.buffer.getText() : session.terminal.buffer.getText(selection);
            if (text.isEmpty) {
              if (mounted) showToast(context, 'Nothing to copy', icon: Icons.info_outline_rounded);
              return;
            }
            await Clipboard.setData(ClipboardData(text: text));
            session.terminalController.clearSelection();
            if (mounted) showToast(context, 'Copied ${text.length} characters', icon: Icons.copy_rounded);
          },
        ),
        ActionSheetItem(
          label: 'Select all',
          icon: Icons.select_all_rounded,
          onTap: _selectAllText,
        ),
        ActionSheetItem(
          label: 'Paste',
          icon: Icons.paste_rounded,
          onTap: _pasteClipboard,
        ),
      ],
    );
  }

  /// App-level ⌘ shortcuts, matching a Mac terminal: ⌘C copy, ⌘V paste,
  /// ⌘A select all, ⌘K clear, ⌘W close tab, ⌘T new tab.
  bool _handleMetaChord(String key) {
    final terminal = _session.terminal;
    final controller = _session.terminalController;
    switch (key) {
      case 'c':
        if (controller.selection == null) {
          if (mounted) showToast(context, 'Select some text first', icon: Icons.info_outline_rounded);
          return true;
        }
        _copySelection();
        return true;
      case 'v':
        Clipboard.getData(Clipboard.kTextPlain).then((data) {
          final text = data?.text;
          if (text == null || text.isEmpty) return;
          terminal.paste(text);
          if (mounted) showToast(context, 'Pasted', icon: Icons.paste_rounded);
        });
        return true;
      case 'a':
        _selectAllText();
        return true;
      case 'k':
        terminal.eraseScrollbackOnly();
        terminal.eraseDisplay();
        return true;
      case 'w':
        _closeTab(_session);
        return true;
      case 't':
        _newTab();
        return true;
      default:
        return false;
    }
  }

  Future<void> _newTab() async {
    final app = context.read<AppState>();
    final manager = context.read<SessionManager>();
    final value = await showOptionSheet<String>(
      context,
      title: 'New session',
      subtitle: 'Open another server in a tab',
      options: [
        for (final host in app.hosts)
          (
            value: 'host:${host.id}',
            label: host.displayName,
            subtitle: host.connectionLine,
            icon: HostAvatar.iconFor(host.iconKey),
          ),
        (value: 'demo', label: 'Demo sandbox', subtitle: 'No server required', icon: Icons.terminal_rounded),
        (value: 'new', label: 'New host…', subtitle: 'Add and connect a server', icon: Icons.add_rounded),
      ],
    );
    if (value == null || !mounted) return;
    if (value == 'new') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HostEditorScreen()));
      return;
    }
    if (value == 'demo') {
      final session = manager.openDemo();
      _switchTo(session);
      return;
    }
    final host = app.hostById(value.substring(5));
    if (host == null) return;
    final session = await manager.openHost(host);
    if (mounted) _switchTo(session);
  }

  Future<void> _closeTab(TerminalSession session) async {
    final manager = context.read<SessionManager>();
    final settings = context.read<AppState>().settings;
    if (settings.confirmOnClose && session.isConnected && !session.isDemoSession) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Close ${session.host.displayName}?',
        message: 'The SSH session will be disconnected. Your saved host stays in the vault.',
        confirmLabel: 'Close session',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
    }
    final closingActive = session.id == _session.id;
    if (manager.sessions.length == 1) {
      await manager.close(session.id);
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final remaining = manager.sessions.where((s) => s.id != session.id).toList();
    await manager.close(session.id);
    if (!mounted) return;
    if (closingActive && remaining.isNotEmpty) {
      _switchTo(remaining.first);
    }
  }

  Future<void> _showMenu() async {
    final manager = context.read<SessionManager>();
    final session = _session;
    await showActionSheet(
      context,
      title: session.host.displayName,
      subtitle: '${session.statusLabel} · ${session.host.connectionLine}',
      actions: [
        ActionSheetItem(
          label: 'Quick commands',
          subtitle: 'Snippets, history and one-tap commands',
          icon: Icons.data_object_rounded,
          onTap: () => showQuickCommands(context, session),
        ),
        ActionSheetItem(
          label: 'New window',
          subtitle: session.isDemoSession
              ? 'A separate demo shell with its own tmux session'
              : 'An independent tmux session on the same host',
          icon: Icons.open_in_new_rounded,
          onTap: () async {
            final newSession = session.isDemoSession
                ? manager.openDemo(forceNew: true)
                : await manager.openHost(session.host, forceNew: true);
            if (!mounted) return;
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => TerminalScreen(session: newSession)),
            );
          },
        ),
        ActionSheetItem(
          label: 'Settings',
          subtitle: 'Themes, fonts, AI, security and data',
          icon: Icons.settings_outlined,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SettingsScreen(showBack: true)),
          ),
        ),
        ActionSheetItem(
          label: 'Ask AI',
          subtitle: 'Describe a task and insert the generated command',
          icon: Icons.auto_awesome_rounded,
          onTap: () => showAiCommandSheet(context, session),
        ),
        ActionSheetItem(
          label: session.isDemoSession ? 'Persistent session (simulated)' : 'Enable persistent sessions',
          subtitle: session.isDemoSession
              ? 'Simulated tmux · the demo tab is restored when you reopen the app'
              : 'Manual fallback if automatic setup is unavailable on this host',
          icon: Icons.layers_outlined,
          onTap: () => _setupPersistentSession(session),
        ),
        ActionSheetItem(
          label: session.recorder.isRecording ? 'Stop recording' : 'Record session',
          subtitle: session.recorder.isRecording
              ? 'Tap to stop and share the transcript'
              : 'Pro · save a clean text transcript of this terminal',
          icon: session.recorder.isRecording ? Icons.stop_circle_outlined : Icons.fiber_manual_record_outlined,
          onTap: () async {
            if (!session.recorder.isRecording) {
              final unlocked = await requirePro(context, feature: 'session recording');
              if (!unlocked || !mounted) return;
              session.recorder.start();
              showToast(context, 'Recording started', icon: Icons.fiber_manual_record_rounded);
              setState(() {});
              return;
            }
            await _shareRecording(session);
          },
        ),
        if (!session.recorder.isRecording && session.recorder.bytes > 0)
          ActionSheetItem(
            label: 'Share last recording',
            subtitle: '${session.recorder.lineCount} lines · ${session.recorder.bytes} bytes',
            icon: Icons.ios_share_rounded,
            onTap: () => _shareRecording(session),
          ),
        ActionSheetItem(
          label: 'tmux sessions',
            subtitle: 'Pro · switch, attach or kill remote sessions',
            icon: Icons.layers_outlined,
            onTap: () async {
              final unlocked = await requirePro(context, feature: 'tmux session manager');
              if (unlocked && mounted) await showTmuxSessions(context, session);
            },
          ),
        ActionSheetItem(
          label: 'Server dashboard',
          subtitle: 'Pro · CPU, memory, disk, services and Docker',
          icon: Icons.monitor_heart_outlined,
          onTap: () async {
            final unlocked = await requirePro(context, feature: 'server dashboard');
            if (!unlocked || !mounted) return;
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DashboardScreen(session: session)));
          },
        ),
        ActionSheetItem(
          label: 'Multi-exec',
          subtitle: 'Pro · run a command on several hosts',
          icon: Icons.dynamic_feed_outlined,
          onTap: () async {
            final unlocked = await requirePro(context, feature: 'multi-exec');
            if (!unlocked || !mounted) return;
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MultiExecScreen(initialHostId: session.host.id)));
          },
        ),
        ActionSheetItem(
          label: 'Session tools',
          subtitle: 'Snippets, history, keys and theme',
          icon: Icons.widgets_outlined,
          onTap: () => showSessionTools(context, session),
        ),
        ActionSheetItem(
          label: 'Terminal tips',
          subtitle: 'Gestures, copy/paste, AI, themes, sessions and more',
          icon: Icons.help_outline_rounded,
          onTap: () => _showTerminalTips(),
        ),
        ActionSheetItem(
          label: 'Browse files (SFTP)',
          subtitle: session.isDemoSession ? 'Explore the simulated Linux filesystem' : null,
          icon: Icons.folder_open_rounded,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SftpScreen(session: session))),
        ),
        ActionSheetItem(
          label: 'Port forwarding',
          subtitle: session.isDemoSession ? 'Simulated local and dynamic tunnels' : null,
          icon: Icons.alt_route_rounded,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ForwardsScreen(session: session))),
        ),
        ActionSheetItem(
          label: 'Connection info',
          subtitle: 'SSH command, user, IP and public key',
          icon: Icons.info_outline_rounded,
          onTap: () => showConnectionInfo(context, session.host),
        ),
        ActionSheetItem(
          label: 'Full session history',
          subtitle: 'Read and search everything from the start, including tmux scrollback',
          icon: Icons.history_rounded,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionHistoryScreen(session: session))),
        ),
        ActionSheetItem(
          label: 'Scroll to bottom',
          icon: Icons.vertical_align_bottom_rounded,
          onTap: _scrollBottom,
        ),
        ActionSheetItem(
          label: 'Copy selection',
          subtitle: 'Long-press the terminal to select text',
          icon: Icons.copy_rounded,
          onTap: _copySelection,
        ),
        ActionSheetItem(
          label: session.terminalController.selection == null ? 'Share transcript' : 'Share selection',
          subtitle: 'Use the system share sheet',
          icon: Icons.ios_share_rounded,
          onTap: () async {
            final selection = session.terminalController.selection;
            final text = selection == null ? session.terminal.buffer.getText() : session.terminal.buffer.getText(selection);
            if (text.isEmpty) {
              if (mounted) showToast(context, 'Nothing to share', icon: Icons.info_outline_rounded);
              return;
            }
            final box = context.findRenderObject() as RenderBox?;
            await SharePlus.instance.share(ShareParams(
              text: text,
              subject: session.host.displayName,
              sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
            ));
          },
        ),
        ActionSheetItem(
          label: 'Copy transcript',
          icon: Icons.description_outlined,
          onTap: () async {
            final text = session.terminal.buffer.getText();
            await Clipboard.setData(ClipboardData(text: text));
            if (!mounted) return;
            showToast(context, 'Terminal transcript copied', icon: Icons.check_rounded);
          },
        ),
        ActionSheetItem(
          label: 'Paste',
          icon: Icons.paste_rounded,
          onTap: _pasteClipboard,
        ),
        ActionSheetItem(
          label: _keyBarVisible ? 'Hide key bar' : 'Show key bar',
          icon: Icons.keyboard_rounded,
          onTap: () {
            setState(() => _keyBarVisible = !_keyBarVisible);
            FocusScope.of(context).requestFocus(_focusNode);
          },
        ),
        ActionSheetItem(
          label: 'Text size',
          icon: Icons.text_fields_rounded,
          onTap: _showTextSize,
        ),
        ActionSheetItem(
          label: 'Terminal theme',
          icon: Icons.palette_outlined,
          onTap: _showTheme,
        ),
        ActionSheetItem(
          label: 'Edit host',
          icon: Icons.edit_outlined,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HostEditorScreen(host: session.host))),
        ),
        ActionSheetItem(
          label: session.canReconnect ? 'Reconnect' : 'Disconnect',
          icon: session.canReconnect ? Icons.refresh_rounded : Icons.power_settings_new_rounded,
          onTap: () {
            if (session.canReconnect) {
              manager.reconnect(session.id);
            } else {
              session.disconnect();
            }
          },
        ),
      ],
      cancelLabel: 'Close',
    );
    if (mounted) _focusNode.requestFocus();
  }

  Future<void> _shareRecording(TerminalSession session) async {
    session.recorder.stop();
    if (mounted) setState(() {});
    final file = await session.recorder.exportText();
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'text/plain')],
      subject: '${session.host.displayName} recording',
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> _setupPersistentSession(TerminalSession session) async {
    if (session.isDemoSession) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Enable persistent sessions?',
        message: 'The demo simulates tmux. This tab is already restored when you reopen the app; enabling persistent sessions marks the simulated tmux session as active and keeps the demo where it is.',
        confirmLabel: 'Enable',
      );
      if (!confirmed || !mounted) return;
      session.enableDemoPersistence();
      showToast(context, 'Persistent session enabled (simulated tmux)', icon: Icons.layers_outlined);
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Enable persistent sessions?',
      message: 'SSHLink will install tmux on ${session.host.displayName} using the system package manager. The terminal will ask for the sudo password if needed. After installation the shell restarts inside tmux and survives disconnects.',
      confirmLabel: 'Install tmux',
    );
    if (!confirmed || !mounted) return;
    const script = "if ! command -v tmux >/dev/null 2>&1; then "
        "if command -v apt-get >/dev/null 2>&1; then sudo apt-get update && sudo apt-get install -y tmux; "
        "elif command -v dnf >/dev/null 2>&1; then sudo dnf install -y tmux; "
        "elif command -v pacman >/dev/null 2>&1; then sudo pacman -S --noconfirm tmux; "
        "elif command -v apk >/dev/null 2>&1; then sudo apk add tmux; "
        "else echo 'No supported package manager. Install tmux manually.'; fi; fi; "
        "if command -v tmux >/dev/null 2>&1; then exec tmux new -A -s sshlink; fi";
    session.sendCommand(script, recordHistory: false);
    showToast(context, 'Follow the tmux installation in the terminal', icon: Icons.layers_outlined);
    _focusNode.requestFocus();
  }

  Future<void> _showTextSize() async {
    var size = _session.fontSize;
    await showAppSheet<void>(
      context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(title: 'Text size', subtitle: '${size.round()} pt', onClose: () => Navigator.pop(sheetContext)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Text('A', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12)),
                        Expanded(
                          child: Slider(
                            value: size,
                            min: 9,
                            max: 22,
                            divisions: 13,
                            onChanged: (value) {
                              setSheetState(() => size = value);
                              _session.updateAppearance(size: value);
                            },
                          ),
                        ),
                        const Text('A', style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 22)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF121316),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'demo@sshlink ~ ❯ ls -la',
                        style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: size, color: const Color(0xFFE6E6E3)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showTheme() {
    return showAppSheet<void>(
      context,
      expand: true,
      builder: (_) => _ThemeSheet(session: _session),
    );
  }

  void _scrollBottom() {
    if (!_terminalScroll.hasClients) return;
    _terminalScroll.jumpTo(_terminalScroll.position.maxScrollExtent);
    if (context.read<AppState>().settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _attachFile() async {
    final session = _session;
    final source = await showAttachSourceSheet(context);
    if (source == null || !mounted) return;
    final attachments = await _pickAttachments(source);
    if (attachments.isEmpty || !mounted) return;

    RemoteFileSystem sftp;
    try {
      sftp = await session.openSftp();
    } catch (error) {
      if (mounted) showToast(context, 'Cannot open SFTP: $error', icon: Icons.error_outline_rounded, error: true);
      return;
    }

    final inserted = <String>[];
    for (final file in attachments) {
      try {
        var localPath = file.path;
        if (localPath == null && file.readBytes != null) {
          final dir = await getTemporaryDirectory();
          final temp = File('${dir.path}/${file.name}');
          await temp.writeAsBytes(await file.readBytes!(), flush: true);
          localPath = temp.path;
        }
        if (localPath == null) continue;
        final remotePath = session.isDemoSession
            ? '/home/demo/Downloads/${file.name}'
            : '/tmp/sshlink_${DateTime.now().millisecondsSinceEpoch}_${file.name}';
        await sftp.uploadFile(localPath, remotePath);
        inserted.add("'$remotePath'");
      } catch (error) {
        if (mounted) showToast(context, 'Upload failed: $error', icon: Icons.error_outline_rounded, error: true);
      }
    }
    if (inserted.isNotEmpty) {
      session.sendText('${inserted.join(' ')} ');
      if (mounted) showToast(context, inserted.length == 1 ? 'File uploaded · path inserted' : '${inserted.length} files uploaded', icon: Icons.attach_file_rounded);
    }
    _focusNode.requestFocus();
  }

  Future<List<_Attachment>> _pickAttachments(AttachSource source) async {
    try {
      if (source == AttachSource.files) {
        final files = await FilePicker.pickFiles();
        return [
          for (final file in files)
            _Attachment(name: file.name, path: file.path, readBytes: file.readAsBytes),
        ];
      }
      final picker = ImagePicker();
      if (source == AttachSource.camera) {
        final photo = await picker.pickImage(source: ImageSource.camera, imageQuality: 90);
        return photo == null ? const [] : [_Attachment(name: photo.name, path: photo.path)];
      }
      final photos = await picker.pickMultiImage(imageQuality: 90);
      return [for (final photo in photos) _Attachment(name: photo.name, path: photo.path)];
    } catch (error) {
      if (mounted) {
        showToast(context, 'Cannot open the picker: $error', icon: Icons.error_outline_rounded, error: true);
      }
      return const [];
    }
  }

  void _toggleKeyboard() {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (keyboardOpen) {
      _focusNode.unfocus();
      FocusManager.instance.primaryFocus?.unfocus();
    } else {
      _focusNode.requestFocus();
      _terminalViewKey.currentState?.requestKeyboard();
    }
    if (context.read<AppState>().settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  void _sendKey(String key) {
    if (key == 'ctrl' || key == 'alt' || key == 'shift' || key == 'meta') {
      _session.toggleModifier(key);
      _focusNode.requestFocus();
      return;
    }
    if (key == 'keyboard') {
      _toggleKeyboard();
      return;
    }
    _session.sendKeyBarKey(key);
    if (context.read<AppState>().settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<SessionManager>();
    final session = _session;
    if (!manager.sessions.any((s) => s.id == session.id)) {
      return const SizedBox.shrink();
    }
    final palette = TerminalPalette.resolve(session.paletteId, Theme.of(context).brightness);
    final theme = palette.theme;
    final app = context.watch<AppState>();
    final settings = app.settings;
    final connected = session.isConnected;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: palette.isLight ? Brightness.dark : Brightness.light,
        statusBarBrightness: palette.isLight ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: palette.isLight ? Brightness.dark : Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: theme.background,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Column(
            children: [
              Container(
                color: theme.background,
                child: Column(
                  children: [
                    _TerminalHeader(
                      session: session,
                      onBack: () => Navigator.of(context).maybePop(),
                      onSftp: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SftpScreen(session: session))),
                      onClipboard: _pasteClipboard,
                      onClipboardMenu: _showClipboard,
                      onTools: () => showSessionTools(context, session),
                      onHistory: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionHistoryScreen(session: session))),
                      onMenu: _showMenu,
                      theme: theme,
                    ),
                    _TabStrip(
                      sessions: manager.sessions,
                      activeId: session.id,
                      theme: theme,
                      onSelect: _switchTo,
                      onClose: _closeTab,
                      onAdd: _newTab,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: theme.background,
                  child: Stack(
                    key: _terminalAreaKey,
                    children: [
                      Positioned.fill(
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: _onTuiPointerDown,
                          onPointerUp: _onTuiPointerUp,
                          onPointerCancel: _onTuiPointerUp,
                          onPointerMove: _onTuiPointerMove,
                          onPointerSignal: _onTuiPointerSignal,
                          onPointerPanZoomUpdate: _onTuiPanZoomUpdate,
                          child: TerminalView(
                            session.terminal,
                            key: _terminalViewKey,
                            controller: session.terminalController,
                            scrollController: _terminalScroll,
                            theme: theme,
                            focusNode: _focusNode,
                            autofocus: true,
                            deleteDetection: true,
                            simulateScroll: false,
                            cursorType: switch (settings.cursorStyle) {
                              CursorStyle.block => TerminalCursorType.block,
                              CursorStyle.underline => TerminalCursorType.underline,
                              CursorStyle.bar => TerminalCursorType.verticalBar,
                            },
                            textStyle: TerminalStyle(
                              fontFamily: fontFamilyFor(settings.terminalFontId, settings.importedFonts),
                              fontSize: session.fontSize,
                              height: settings.terminalLineHeight,
                            ),
                            padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                            keyboardType: TextInputType.visiblePassword,
                            keyboardAppearance: palette.isLight ? Brightness.light : Brightness.dark,
                            backgroundOpacity: 1,
                          ),
                        ),
                      ),
                      if (_atHistoryTop)
                        Positioned(
                          top: 10,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Material(
                              color: theme.background.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(20),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => SessionHistoryScreen(session: session)),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.history_rounded, size: 14, color: theme.foreground),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Full history',
                                        style: TextStyle(fontFamily: 'Manrope', fontSize: 11.5, fontWeight: FontWeight.w700, color: theme.foreground),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (!connected)
                        _StatusOverlay(
                          session: session,
                          theme: theme,
                          onRetry: () {
                            if (session.isDemoSession) {
                              Navigator.of(context).pop();
                            } else {
                              manager.reconnect(session.id);
                            }
                          },
                          onEdit: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HostEditorScreen(host: session.host))),
                          onClose: () => _closeTab(session),
                        ),
                      ..._selectionOverlay(theme),
                    ],
                  ),
                ),
              ),
              if (session.isConnected && settings.commandSuggestions)
                TerminalSuggestionBar(
                  session: session,
                  theme: theme,
                  onCompleted: () => _focusNode.requestFocus(),
                ),
              if (session.isConnected)
                TerminalAiBar(
                  session: session,
                  theme: theme,
                  onCompleted: () => _focusNode.requestFocus(),
                ),
              if (session.isConnected && settings.showKeyBar && _keyBarVisible)
                TerminalKeyBar(
                  theme: theme,
                  keys: settings.keyBarKeys,
                  ctrlActive: session.ctrlActive,
                  altActive: session.altActive,
                  shiftActive: session.shiftActive,
                  metaActive: session.metaActive,
                  keyboardOpen: MediaQuery.viewInsetsOf(context).bottom > 0,
                  onKey: _sendKey,
                  onQuickCommands: () => showQuickCommands(context, session),
                  onExtendedKeys: () => showExtendedKeys(context, session),
                  onAttach: _attachFile,
                  historyMode: _historyMode,
                  onToggleHistory: () {
                    setState(() => _historyMode = !_historyMode);
                    _focusNode.requestFocus();
                    showToast(
                      context,
                      _historyMode
                          ? 'History mode: swipe up/down to recall commands'
                          : 'Scroll mode: swipe to read the buffer',
                      icon: Icons.history_rounded,
                    );
                  },
                ),
              if (session.isConnected)
                Container(
                  color: theme.background,
                  padding: const EdgeInsets.fromLTRB(12, 3, 12, 5),
                  child: Row(
                    children: [
                      StatusDot(color: theme.green, size: 5),
                      const SizedBox(width: 5),
                      Text(
                        session.isDemoSession ? 'sandbox' : 'ssh · trust on first use',
                        style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 8.5, color: theme.foreground.withValues(alpha: 0.35)),
                      ),
                      const Spacer(),
                      Text(
                        '${_formatBytes(session.bytesIn)} in  ·  ${_formatBytes(session.bytesOut)} out',
                        style: TextStyle(fontFamily: AppTheme.monoFamily, fontSize: 8.5, color: theme.foreground.withValues(alpha: 0.35)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '${bytes}B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)}K';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)}M';
  }
}

class _SelectionAction extends StatelessWidget {
  const _SelectionAction({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: foreground),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, fontWeight: FontWeight.w600, color: foreground),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeSheet extends StatefulWidget {
  const _ThemeSheet({required this.session});

  final TerminalSession session;

  @override
  State<_ThemeSheet> createState() => _ThemeSheetState();
}

class _ThemeSheetState extends State<_ThemeSheet> {
  late bool _usingGlobal;
  late String _selected;

  @override
  void initState() {
    super.initState();
    final host = widget.session.state.hostById(widget.session.host.id);
    _usingGlobal = host?.terminalPaletteId == null;
    _selected = _usingGlobal ? '__global__' : widget.session.paletteId;
  }

  Future<void> _apply(String id) async {
    final session = widget.session;
    if (id == '__global__') {
      await session.state.patchHost(session.host.id, (host) => host.copyWith(clearPalette: true));
      session.updateAppearance(palette: session.state.settings.terminalPaletteId);
      if (mounted) {
        setState(() {
          _usingGlobal = true;
          _selected = '__global__';
        });
      }
      return;
    }
    await session.state.patchHost(session.host.id, (host) => host.copyWith(terminalPaletteId: id));
    session.updateAppearance(palette: id);
    if (mounted) {
      setState(() {
        _usingGlobal = false;
        _selected = id;
      });
    }
  }

  Future<void> _customize() async {
    final session = widget.session;
    final brightness = Theme.of(context).brightness;
    final base = _usingGlobal
        ? TerminalPalette.resolve(session.state.settings.terminalPaletteId, brightness)
        : TerminalPalette.resolve(_selected, brightness);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CustomThemeScreen(
        initialColors: themeToColors(base.theme),
        initialName: base.name,
        basePaletteId: base.id,
      ),
    ));
    if (!mounted) return;
    await session.state.patchHost(
      session.host.id,
      (host) => host.copyWith(terminalPaletteId: TerminalPalette.customId),
    );
    session.updateAppearance(palette: TerminalPalette.customId);
    if (mounted) {
      setState(() {
        _usingGlobal = false;
        _selected = TerminalPalette.customId;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final palettes = TerminalPalette.choices(brightness);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'Terminal theme',
          subtitle: 'Saved for ${widget.session.host.displayName}',
          onClose: () => Navigator.pop(context),
        ),
        Flexible(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            children: [
              _ThemeChoice(
                title: 'Use global theme',
                subtitle: TerminalPalette.resolve(widget.session.state.settings.terminalPaletteId, brightness).name,
                selected: _usingGlobal,
                leading: Icon(Icons.public_rounded, size: 20, color: c.primaryText),
                onTap: () => _apply('__global__'),
              ),
              for (final palette in palettes)
                _ThemeChoice(
                  title: palette.name,
                  subtitle: palette.isLight ? 'Light' : 'Dark',
                  selected: !_usingGlobal && _selected == palette.id,
                  leading: _ThemeSwatch(palette: palette),
                  onTap: () => _apply(palette.id),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Done',
                  icon: Icons.check_rounded,
                  onPressed: () => Navigator.pop(context),
                  height: 48,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: 'Customize',
                  icon: Icons.tune_rounded,
                  onPressed: _customize,
                  height: 48,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.leading,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final Widget leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        radius: 16,
        shadow: false,
        border: true,
        color: selected ? c.surfaceAlt : null,
        onTap: onTap,
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  Text(subtitle, style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: c.secondaryText)),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, size: 20, color: c.primaryText),
          ],
        ),
      ),
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({required this.palette});

  final TerminalPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 40,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(color: palette.theme.background, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 30, height: 4, decoration: BoxDecoration(color: palette.theme.green, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 4),
          Container(width: 20, height: 4, decoration: BoxDecoration(color: palette.theme.blue, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 4),
          Container(width: 26, height: 4, decoration: BoxDecoration(color: palette.theme.yellow, borderRadius: BorderRadius.circular(2))),
        ],
      ),
    );
  }
}

class _Attachment {
  const _Attachment({required this.name, this.path, this.readBytes});

  final String name;
  final String? path;
  final Future<Uint8List> Function()? readBytes;
}

class _TerminalHeader extends StatelessWidget {
  const _TerminalHeader({
    required this.session,
    required this.onBack,
    required this.onSftp,
    required this.onClipboard,
    required this.onClipboardMenu,
    required this.onTools,
    required this.onHistory,
    required this.onMenu,
    required this.theme,
  });

  final TerminalSession session;
  final VoidCallback onBack;
  final VoidCallback? onSftp;
  final VoidCallback onClipboard;
  final VoidCallback onClipboardMenu;
  final VoidCallback onTools;
  final VoidCallback onHistory;
  final VoidCallback onMenu;
  final TerminalTheme theme;

  @override
  Widget build(BuildContext context) {
    final foreground = theme.foreground;
    final statusColor = switch (session.status) {
      SessionStatus.connected => theme.green,
      SessionStatus.failed => theme.red,
      SessionStatus.disconnected => theme.brightBlack,
      _ => theme.yellow,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: Row(
        children: [
          _DarkCircleButton(icon: Icons.arrow_back_ios_new_rounded, onTap: onBack, foreground: foreground, size: 36),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        session.host.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: foreground,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    StatusDot(color: statusColor, size: 6, glow: session.isConnected),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  session.isConnected
                      ? '${session.isDemoSession ? 'demo' : session.host.username}@${session.host.address}'
                      : session.statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.monoFamily,
                    fontSize: 9.5,
                    color: foreground.withValues(alpha: 0.45),
                  ),
                ),
              ],
            ),
          ),
          _DarkCircleButton(
            icon: Icons.content_paste_rounded,
            onTap: onClipboard,
            onLongPress: onClipboardMenu,
            foreground: foreground,
            size: 36,
            tooltip: 'Paste · hold for copy',
          ),
          const SizedBox(width: 6),
          _DarkCircleButton(
            icon: Icons.widgets_outlined,
            onTap: onTools,
            foreground: foreground,
            size: 36,
            tooltip: 'Session tools',
          ),
          const SizedBox(width: 6),
          _DarkCircleButton(
            icon: Icons.history_rounded,
            onTap: onHistory,
            foreground: foreground,
            size: 36,
            tooltip: 'Full session history',
          ),
          const SizedBox(width: 6),
          if (onSftp != null) ...[
            _DarkCircleButton(
              icon: Icons.folder_open_rounded,
              onTap: onSftp!,
              foreground: foreground,
              size: 36,
              tooltip: 'SFTP',
            ),
            const SizedBox(width: 6),
          ],
          _DarkCircleButton(
            icon: Icons.more_horiz_rounded,
            onTap: onMenu,
            foreground: foreground,
            size: 36,
            tooltip: 'Menu',
          ),
        ],
      ),
    );
  }
}

class _DarkCircleButton extends StatelessWidget {
  const _DarkCircleButton({
    required this.icon,
    required this.onTap,
    required this.foreground,
    this.onLongPress,
    this.size = 36,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Color foreground;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: foreground.withValues(alpha: 0.075),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.42, color: foreground.withValues(alpha: 0.8)),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class _TabStrip extends StatelessWidget {
  const _TabStrip({
    required this.sessions,
    required this.activeId,
    required this.theme,
    required this.onSelect,
    required this.onClose,
    required this.onAdd,
  });

  final List<TerminalSession> sessions;
  final String activeId;
  final TerminalTheme theme;
  final ValueChanged<TerminalSession> onSelect;
  final ValueChanged<TerminalSession> onClose;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: sessions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final session = sessions[index];
                final active = session.id == activeId;
                return GestureDetector(
                  onTap: () => onSelect(session),
                  onLongPress: () => onClose(session),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.fromLTRB(10, 0, 4, 0),
                    decoration: BoxDecoration(
                      color: active ? theme.foreground.withValues(alpha: 0.1) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: active ? theme.foreground.withValues(alpha: 0.08) : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusDot(
                          color: session.recorder.isRecording
                              ? theme.red
                              : session.isConnected
                                  ? theme.green
                                  : theme.brightBlack,
                          size: 5,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          session.tabTitle,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11.5,
                            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                            color: active ? theme.foreground : theme.foreground.withValues(alpha: 0.45),
                          ),
                        ),
                        const SizedBox(width: 2),
                        InkWell(
                          onTap: () => onClose(session),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: Icon(
                              Icons.close_rounded,
                              size: 12,
                              color: theme.foreground.withValues(alpha: active ? 0.55 : 0.25),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(9),
            child: Container(
              width: 30,
              height: 30,
              margin: const EdgeInsets.only(right: 10),
              child: Icon(Icons.add_rounded, size: 19, color: theme.foreground.withValues(alpha: 0.6)),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusOverlay extends StatelessWidget {
  const _StatusOverlay({
    required this.session,
    required this.theme,
    required this.onRetry,
    required this.onEdit,
    required this.onClose,
  });

  final TerminalSession session;
  final TerminalTheme theme;
  final VoidCallback onRetry;
  final VoidCallback onEdit;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final failed = session.status == SessionStatus.failed;
    final disconnected = session.status == SessionStatus.disconnected;
    return Positioned.fill(
      child: Container(
        color: theme.background.withValues(alpha: 0.94),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!failed && !disconnected)
                  SizedBox(
                    width: 34,
                    height: 34,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: theme.cursor),
                  )
                else
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: (failed ? theme.red : theme.brightBlack).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      failed ? Icons.wifi_off_rounded : Icons.power_settings_new_rounded,
                      color: failed ? theme.red : theme.foreground,
                      size: 24,
                    ),
                  ),
                const SizedBox(height: 18),
                Text(
                  failed ? 'Could not connect' : disconnected ? 'Session ended' : session.statusLabel,
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 18, fontWeight: FontWeight.w700, color: theme.foreground),
                ),
                const SizedBox(height: 7),
                Text(
                  failed
                      ? session.errorMessage ?? 'Check the host address and credentials.'
                      : disconnected
                          ? session.errorMessage ?? 'The connection was closed.'
                          : 'Establishing a secure channel with ${session.host.address}:${session.host.port}…',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.5, color: theme.foreground.withValues(alpha: 0.55)),
                ),
                const SizedBox(height: 20),
                if (!failed && !disconnected)
                  Text(
                    'Host key verification may ask for your approval.',
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 10.5, color: theme.foreground.withValues(alpha: 0.3)),
                  ),
                if (failed || disconnected) ...[
                  SizedBox(
                    width: 230,
                    child: FilledButton(
                      onPressed: onRetry,
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.cursor,
                        foregroundColor: theme.background,
                        minimumSize: const Size(0, 46),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        failed ? 'Try again' : 'Reconnect',
                        style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                  ),
                  if (!session.isDemoSession) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: onEdit,
                      child: Text(
                        'Edit host',
                        style: TextStyle(fontFamily: 'Manrope', color: theme.foreground.withValues(alpha: 0.55), fontWeight: FontWeight.w600, fontSize: 12.5),
                      ),
                    ),
                  ],
                  TextButton(
                    onPressed: onClose,
                    child: Text(
                      'Close tab',
                      style: TextStyle(fontFamily: 'Manrope', color: theme.foreground.withValues(alpha: 0.35), fontWeight: FontWeight.w600, fontSize: 12.5),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}


class _TipRow extends StatelessWidget {
  const _TipRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: c.primaryText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.45, color: c.secondaryText),
            ),
          ),
        ],
      ),
    );
  }
}
