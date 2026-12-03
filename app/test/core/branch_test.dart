import 'package:deck/core/classify/branch.dart';
import 'package:deck/core/models/card.dart';
import 'package:flutter_test/flutter_test.dart';

BranchWork _w(String branch, {String path = '/w/acme/.claude/worktrees/x', int uncommitted = 0, String? title}) =>
    (project: 'acme', root: '/w/acme', path: path, branch: branch, uncommitted: uncommitted, title: title);

DeckCard _card(String key, String provider, String ref, {int? iid, List<String> refs = const []}) => DeckCard(
  key: key,
  provider: provider,
  lane: Lane.task,
  ref: ref,
  url: '',
  title: '',
  next: '',
  bucket: Bucket.action,
  score: 0,
  path: iid == null ? null : 'acme/app',
  iid: iid,
  refs: refs,
);

void main() {
  test('a branch with nothing on the board becomes a task card', () {
    final c = branchCards([_w('fix/login-crash', uncommitted: 2)], const []).single;
    expect(c.key, 'tree:/w/acme/.claude/worktrees/x');
    expect(c.provider, branchProvider);
    expect(c.lane, Lane.task);
    expect(c.bucket, Bucket.action);
    expect(c.title, 'Login crash');
    expect(c.ref, 'fix/login-crash');
    expect(c.project, 'acme');
    expect(c.next, 'Commit it and open a merge request.');
    expect(c.tags.single.label, '2 uncommitted');
  });

  test("the session's title wins over the branch name", () {
    expect(branchCards([_w('wip', title: 'Retry the token refresh')], const []).single.title, 'Retry the token refresh');
  });

  test('a merge request from the branch stands for it', () {
    final mr = _card('gitlab:acme/app!9', 'gitlab', 'app!9', iid: 9, refs: ['fix/login-crash']);
    expect(branchCards([_w('fix/login-crash')], [mr]), isEmpty);
    expect(branchCards([_w('fix/other')], [mr]), hasLength(1));
  });

  test('a ticket the branch names stands for it', () {
    final ticket = _card('jira:AVPN-12', 'jira', 'AVPN-12');
    expect(branchCards([_w('feat/avpn-12-login')], [ticket]), isEmpty);
    expect(branchCards([_w('worktree-AVPN-12')], [ticket]), isEmpty);
    // A message about the same ticket is not the work itself.
    expect(
      branchCards(
        [_w('feat/avpn-13')],
        [
          ticket,
          _card('slack:C1/1', 'slack', '#team', refs: ['fix/avpn-13']),
        ],
      ),
      hasLength(1),
    );
  });

  test('base branches are not work', () {
    expect(branchCards([_w('main'), _w('develop')], const []), isEmpty);
  });
}
