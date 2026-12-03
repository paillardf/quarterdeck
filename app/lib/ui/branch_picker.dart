// Picks a branch from a list, filtered as you type: a review's target, a
// new task's source.
import 'package:flutter/material.dart';

import 'theme.dart';

/// A branch from [choices], filtered as you type. Null when cancelled.
Future<String?> pickBranch(BuildContext context, List<String> choices, String current, {String title = 'Target branch'}) => showDialog<String>(
  context: context,
  builder: (_) => _BranchPicker(choices: choices, current: current, title: title),
);

class _BranchPicker extends StatefulWidget {
  const _BranchPicker({required this.choices, required this.current, required this.title});

  final List<String> choices;
  final String current, title;

  @override
  State<_BranchPicker> createState() => _BranchPickerState();
}

class _BranchPickerState extends State<_BranchPicker> {
  var _filter = '';

  @override
  Widget build(BuildContext context) {
    // The current target first, so Enter keeps it.
    final shown = [
      for (final b in [widget.current, ...widget.choices.where((b) => b != widget.current)])
        if (b.toLowerCase().contains(_filter.toLowerCase())) b,
    ];
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        height: 360,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Filter branches', prefixIcon: Icon(Icons.search_rounded, size: 18)),
              onChanged: (v) => setState(() => _filter = v),
              onSubmitted: (_) => shown.isEmpty ? null : Navigator.pop(context, shown.first),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: ListView(
                  children: [
                    for (final b in shown)
                      ListTile(
                        dense: true,
                        selected: b == widget.current,
                        title: Text(b, style: mono(context.t.bodyMedium!)),
                        onTap: () => Navigator.pop(context, b),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
    );
  }
}
