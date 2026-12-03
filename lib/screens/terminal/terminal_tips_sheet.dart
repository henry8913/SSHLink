import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/sheets.dart';
import '../../core/widgets/ui.dart';

/// Shared help sheet, reachable from the terminal menu and from Settings so
/// closing it always returns to the screen that opened it.
Future<void> showTerminalTips(BuildContext context) {
  return showAppSheet<void>(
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
