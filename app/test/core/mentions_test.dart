import 'package:deck/core/mentions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.utc(2026, 10, 1);
  Note n(String author, String body, int day) => (author: author, body: body, at: t0.add(Duration(days: day)));

  test('matches @me, not a longer name or an email', () {
    expect(mentions('@sam.lee can you look?', 'sam.lee'), isTrue);
    expect(mentions('ping @Sam.Lee.', 'sam.lee'), isTrue);
    expect(mentions('cc @sam.leeds', 'sam.lee'), isFalse);
    expect(mentions('mail sam@sam.lee.com', 'sam.lee'), isFalse);
    expect(mentions('@sam.lee-bot', 'sam.lee'), isFalse);
  });

  test('a mention counts until I write after it', () {
    expect(lastMention([n('alex.kim', 'WIP', 0)], 'sam.lee'), isNull);
    expect(lastMention([n('alex.kim', 'WIP', 0), n('alex.kim', '@sam.lee thoughts?', 2)], 'sam.lee'), t0.add(const Duration(days: 2)));
    expect(lastMention([n('alex.kim', '@sam.lee thoughts?', 2), n('sam.lee', 'Looks fine', 3)], 'sam.lee'), isNull);
    expect(lastMention([n('sam.lee', 'Looks fine', 1), n('alex.kim', '@sam.lee again', 4)], 'sam.lee'), t0.add(const Duration(days: 4)));
  });

  test('my own mention of myself does not count', () {
    expect(lastMention([n('sam.lee', 'note to @sam.lee', 0)], 'sam.lee'), isNull);
  });
}
