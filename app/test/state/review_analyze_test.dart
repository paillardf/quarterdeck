// Your own merge request gets the analysis only; a local review of a branch
// hunts bugs, even when that branch has your merge request.
import 'package:deck/core/review/review.dart';
import 'package:deck/state/reviews.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Review review({required bool own, bool local = false, String? folder}) => Review(
    id: 'gitlab-7',
    project: 'app',
    baseRef: 'origin/main',
    headRef: 'feat/x',
    local: local,
    folder: folder,
    own: own,
    createdAt: '2026-01-01T00:00:00Z',
  );

  test('your own merge request, its branch fetched: analysis only', () {
    expect(Reviews.analyzesOnly(review(own: true)), isTrue);
  });

  test('your own merge request, its branch already in your clone: analysis only', () {
    expect(Reviews.analyzesOnly(review(own: true, local: true)), isTrue);
  });

  test('a local review of your branch hunts bugs, even with your merge request', () {
    expect(Reviews.analyzesOnly(review(own: true, local: true, folder: '/work/app')), isFalse);
  });

  test("someone else's merge request hunts bugs", () {
    expect(Reviews.analyzesOnly(review(own: false, local: true)), isFalse);
  });
}
