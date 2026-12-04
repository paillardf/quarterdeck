// The places a thread cites, the last session line, and the preview that
// drops a finding's label.
import 'package:deck/core/review/review.dart';
import 'package:deck/ui/review/code_refs.dart';
import 'package:deck/ui/review/review_screen.dart' show lastSessionStatus;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a thread cites files by path or bare name, each once', () {
    expect(codeRefsIn('`byId` (schedule_repository.dart:41) and lib/garden/plant.dart:3-9, again schedule_repository.dart:41'), [
      (file: 'schedule_repository.dart', line: 41, end: null),
      (file: 'lib/garden/plant.dart', line: 3, end: 9),
    ]);
  });

  test('a link, a time or a version is not a file', () {
    expect(codeRefsIn('https://example.com/a.html:80 at 11:05, v1.2:3'), isEmpty);
  });

  test('the last session says how many findings, none included', () {
    final now = DateTime.utc(2026, 12, 4, 12);
    final at = now.subtract(const Duration(minutes: 5)).toIso8601String();
    expect(
      lastSessionStatus(LastSession(kind: 'prepare', at: at, seconds: 240, costUsd: 0.5, hunted: true), now),
      r'Prepared 5 min ago in 4 min for $0.50. No findings: Claude found nothing to raise.',
    );
    expect(lastSessionStatus(LastSession(kind: 'prepare', at: at, seconds: 30, hunted: true, findings: 2), now), endsWith('2 findings.'));
    expect(lastSessionStatus(LastSession(kind: 'answer', at: at, seconds: 30), now), startsWith('Answered 5 min ago'));
    expect(
      lastSessionStatus(LastSession(kind: 'prepare', at: at, error: 'Timed out after 30 minutes.'), now),
      'The last review session failed 5 min ago: Timed out after 30 minutes.',
    );
  });
}
