import 'package:flutter/material.dart';

import '../../core/review/diff.dart';
import '../theme.dart';
import 'file_diff.dart';

/// What a fix commit changed, so you read it before it is pushed. With
/// [onDecide], the thread the fix answers is decided from here: Accept puts
/// the fix on the branch, Reject leaves it out.
class FixDiffDialog extends StatefulWidget {
  const FixDiffDialog({super.key, required this.sha, required this.files, this.onDecide, this.accepted = false});

  final String sha;
  final Future<List<DiffFile>> files;

  /// The call on the fix's thread: 'accept', 'reject', or null to take an
  /// Accept back. Null when the fix answers no thread you can decide.
  final Future<void> Function(String? decision)? onDecide;

  /// The thread's fix is already accepted.
  final bool accepted;

  @override
  State<FixDiffDialog> createState() => _FixDiffDialogState();
}

class _FixDiffDialogState extends State<FixDiffDialog> {
  var _busy = false;
  String? _error;

  Future<void> _decide(String? decision) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onDecide!(decision);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AlertDialog(
      title: Text('Fix ${widget.sha.substring(0, widget.sha.length.clamp(0, 8))}'),
      content: SizedBox(
        width: 900,
        height: 600,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: FutureBuilder(
                future: widget.files,
                builder: (context, s) => switch (s) {
                  AsyncSnapshot(:final error?) => Text('Could not read the commit: $error'),
                  AsyncSnapshot(data: final files?) when files.isEmpty => const Text('The commit changes no file.'),
                  // FileDiffView is a sliver, with its own gap below.
                  AsyncSnapshot(data: final files?) => CustomScrollView(slivers: [for (final f in files) FileDiffView(file: f)]),
                  _ => const Center(child: CircularProgressIndicator()),
                },
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: context.t.bodySmall!.copyWith(color: c.red)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        if (widget.onDecide != null) ...[
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _decide('reject'),
            icon: Icon(Icons.close_rounded, size: 16, color: c.red),
            label: const Text('Reject'),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : () => _decide(widget.accepted ? null : 'accept'),
            icon: const Icon(Icons.check_rounded, size: 16),
            label: Text(widget.accepted ? 'Take back' : 'Accept'),
          ),
        ],
      ],
    );
  }
}
