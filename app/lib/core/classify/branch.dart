// Work on a branch that nothing else on the board shows: a task started in a
// worktree, or the main checkout on a branch of its own, with no ticket or
// merge request yet. Git lists them; nothing is stored but the card's triage.
// Once a merge request opens on the branch, or the branch names a ticket on
// the board, that card stands for the work and this one goes.
import '../links.dart';
import '../models/card.dart';

/// The provider of branch cards.
const branchProvider = 'branch';

/// One branch checked out in a project. [title] is the one Claude gave the
/// last session there, if any.
typedef BranchWork = ({String project, String root, String path, String branch, int uncommitted, String? title});

/// The card key of the work in [path], also the terminal tab key of a task
/// started there.
String branchKey(String path) => 'tree:$path';

/// Branches that are the base of work, not work.
bool baseBranch(String branch) => const {'main', 'master', 'develop', 'dev', 'trunk'}.contains(branch);

/// True when a card in [cards] already stands for [branch]: a merge request
/// from it, or a ticket its name holds ("feat/AVPN-12-login").
bool coveredBranch(String branch, Iterable<DeckCard> cards) {
  final named = mentionsOf(
    DeckCard(key: '', provider: '', lane: Lane.task, ref: '', url: '', title: '', next: '', bucket: Bucket.action, score: 0, refs: [branch]),
  );
  return cards.any((c) => (c.iid != null && c.refs.contains(branch)) || idsOf(c).any(named.contains));
}

/// "fix/login-crash" → "Login crash".
String branchTitle(String branch) {
  final s = branch.split('/').last.replaceAll(RegExp(r'[-_]+'), ' ').trim();
  return s.isEmpty ? branch : '${s[0].toUpperCase()}${s.substring(1)}';
}

DeckCard classifyBranch(BranchWork w) => DeckCard(
  key: branchKey(w.path),
  provider: branchProvider,
  lane: Lane.task,
  ref: w.branch,
  url: '',
  title: w.title ?? branchTitle(w.branch),
  next: w.uncommitted > 0 ? 'Commit it and open a merge request.' : 'Finish it and open a merge request.',
  tags: [if (w.uncommitted > 0) CardTag(TagTone.neutral, '${w.uncommitted} uncommitted')],
  bucket: Bucket.action,
  score: 55,
  project: w.project,
);

/// A card for each branch in [work] that no card in [cards] covers.
List<DeckCard> branchCards(Iterable<BranchWork> work, Iterable<DeckCard> cards) => [
  for (final w in work)
    if (!baseBranch(w.branch) && !coveredBranch(w.branch, cards)) classifyBranch(w),
];
