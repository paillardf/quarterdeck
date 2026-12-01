// The way around Deck that every screen shares: Home on top of each sidebar
// that is not the board, Notifications, Terminals and Settings at its foot.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state/terminals.dart';
import 'notices/notice_layer.dart';
import 'theme.dart';

/// The house button on the top left of a sidebar: back to the board.
class HomeButton extends StatelessWidget {
  const HomeButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Board',
    visualDensity: VisualDensity.compact,
    color: context.c.label2,
    onPressed: () => context.go('/'),
    icon: const Icon(Icons.home_outlined, size: 18),
  );
}

/// Notifications, Terminals and Settings at the foot of every sidebar.
class SidebarFooter extends ConsumerWidget {
  const SidebarFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final terms = ref.watch(terminalsProvider);
    final style = TextButton.styleFrom(alignment: Alignment.centerLeft, foregroundColor: c.label2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NoticeButton(style: style),
        TextButton.icon(
          style: style,
          onPressed: ref.read(terminalsProvider.notifier).toggle,
          icon: const Icon(Icons.terminal_rounded, size: 16),
          label: Row(
            children: [
              const Text('Terminals'),
              const SizedBox(width: 6),
              if (terms.waitingCount > 0)
                Badge(label: Text('${terms.waitingCount} waiting'), backgroundColor: c.orange)
              else if (terms.tabs.isNotEmpty)
                Text('${terms.tabs.length}', style: context.t.bodySmall),
            ],
          ),
        ),
        TextButton.icon(
          style: style,
          onPressed: () => context.go('/settings'),
          icon: const Icon(Icons.settings_outlined, size: 16),
          label: const Text('Settings'),
        ),
      ],
    );
  }
}
