// When someone tagged you in a merge request, from its description and notes.

/// One piece of text in a merge request: its description or a comment.
typedef Note = ({String author, String body, DateTime at});

/// True when [body] @-mentions [me] ("@sam.lee", not "@sam.leeds" or an
/// email address). A sentence may end right after it ("@sam.lee.").
bool mentions(String body, String me) => RegExp('(^|[^\\w.@-])@${RegExp.escape(me)}(?![\\w-]|\\.\\w)', caseSensitive: false).hasMatch(body);

/// The last time someone else mentioned [me] in [notes], or null when there
/// is none or [me] wrote after it: answering clears the tag.
DateTime? lastMention(Iterable<Note> notes, String me) {
  DateTime? mine, tagged;
  bool later(DateTime? a, DateTime b) => a == null || b.isAfter(a);
  for (final n in notes) {
    if (n.author.toLowerCase() == me.toLowerCase()) {
      if (later(mine, n.at)) mine = n.at;
    } else if (mentions(n.body, me) && later(tagged, n.at)) {
      tagged = n.at;
    }
  }
  return tagged != null && later(mine, tagged) ? tagged : null;
}
