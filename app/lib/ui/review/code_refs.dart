// The files a thread cites as `file:line`: a chip under the message opens
// those lines in place, so the reader follows the reasoning without leaving
// the thread.
import 'package:flutter/material.dart';

import '../../state/reviews.dart' show CodeSnippet;
import '../theme.dart';

/// Loads the lines a thread cites: [file] is a path or a bare file name.
typedef SnippetLoader = Future<CodeSnippet?> Function(String file, int line, int? end);

/// Gives the thread cards below it a way to read the files they cite. With
/// none above it, a card shows no chips.
class CodeRefs extends InheritedWidget {
  const CodeRefs({super.key, required this.load, required super.child});

  final SnippetLoader load;

  static SnippetLoader? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CodeRefs>()?.load;

  @override
  bool updateShouldNotify(CodeRefs old) => old.load != load;
}

/// A file and line a text cites: "settings_notifier.dart:164", "lib/a.dart:3-9".
typedef CodeRef = ({String file, int line, int? end});

final _ref = RegExp(r'(?<![\w/.:-])((?:[\w.-]+/)*[\w-][\w.-]*\.[A-Za-z][A-Za-z0-9]{0,5}):(\d+)(?:-(\d+))?');

/// The places [text] cites, in order, each once. A link (http://...) is not one.
List<CodeRef> codeRefsIn(String text) {
  final seen = <String>{};
  return [
    for (final m in _ref.allMatches(text))
      if (seen.add(m[0]!)) (file: m[1]!, line: int.parse(m[2]!), end: m[3] == null ? null : int.parse(m[3]!)),
  ];
}

/// The chips for the places [text] cites, and the one you opened.
class CodeRefChips extends StatefulWidget {
  const CodeRefChips({super.key, required this.text});

  final String text;

  @override
  State<CodeRefChips> createState() => _CodeRefChipsState();
}

class _CodeRefChipsState extends State<CodeRefChips> {
  CodeRef? _open;
  Future<CodeSnippet?>? _loading;

  @override
  Widget build(BuildContext context) {
    final load = CodeRefs.of(context);
    final refs = load == null ? const <CodeRef>[] : codeRefsIn(widget.text).take(6).toList();
    if (refs.isEmpty) return const SizedBox.shrink();
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final r in refs)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.zero,
                  side: BorderSide(color: r == _open ? c.blue : c.sep),
                  backgroundColor: r == _open ? c.blue.withValues(alpha: .08) : null,
                  avatar: Icon(r == _open ? Icons.expand_less_rounded : Icons.code_rounded, size: 14, color: c.label2),
                  label: Text(
                    '${r.file.split('/').last}:${r.line}${r.end == null ? '' : '-${r.end}'}',
                    style: mono(context.t.bodySmall!.copyWith(fontSize: 11.5)),
                  ),
                  tooltip: r == _open ? 'Hide the code' : 'Show ${r.file} at line ${r.line}',
                  onPressed: () => setState(() {
                    if (_open == r) {
                      _open = null;
                      _loading = null;
                    } else {
                      _open = r;
                      _loading = load!(r.file, r.line, r.end);
                    }
                  }),
                ),
            ],
          ),
          if (_open != null)
            FutureBuilder<CodeSnippet?>(
              future: _loading,
              builder: (context, s) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: s.connectionState != ConnectionState.done
                    ? const SizedBox(
                        height: 18,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox.square(dimension: 12, child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                      )
                    : s.data == null
                    ? Text('${_open!.file} is not in this change\'s files.', style: context.t.bodySmall)
                    : SnippetView(snippet: s.data!),
              ),
            ),
        ],
      ),
    );
  }
}

/// Lines of a file with their numbers, the cited ones marked.
class SnippetView extends StatelessWidget {
  const SnippetView({super.key, required this.snippet});

  final CodeSnippet snippet;

  @override
  Widget build(BuildContext context) {
    final c = context.c, s = snippet;
    final style = mono(context.t.bodySmall!.copyWith(fontSize: 11.5, height: 1.45));
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.sep),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
            child: Text(
              s.path,
              style: style.copyWith(color: c.label2),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          for (var i = 0; i < s.lines.length; i++)
            Container(
              color: s.first + i >= s.line && s.first + i <= s.end ? c.blue.withValues(alpha: .12) : null,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 40,
                    child: Text('${s.first + i}', style: style.copyWith(color: c.label3)),
                  ),
                  Expanded(
                    child: Text(s.lines[i].replaceAll('\t', '  '), style: style, softWrap: false, overflow: TextOverflow.fade),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
