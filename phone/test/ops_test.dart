import 'package:flutter_test/flutter_test.dart';
import 'package:phone/data/ops.dart';

void main() {
  test('object roundtrip', () {
    final doc = {'a': 1, 'b': {'c': 2}};
    expect(applyOps({}, diffObj({}, doc)), doc);
  });

  test('array by id merges, keeps unknown server items', () {
    final ops = diffObj({
      'l': [{'id': 'x', 'v': 1}]
    }, {
      'l': [
        {'id': 'x', 'v': 2},
        {'id': 'y', 'v': 1}
      ]
    });
    expect(ops.length, 1);
    final arr = ops.first['arr'] as Map;
    expect((arr['chg'] as List).length, 1);
    expect((arr['add'] as List).length, 1);
    final out = applyOps({
      'l': [
        {'id': 'x', 'v': 1},
        {'id': 'z', 'v': 9}
      ]
    }, ops);
    final l = out['l'] as List;
    expect(l.firstWhere((e) => e['id'] == 'x')['v'], 2);
    expect(l.any((e) => e['id'] == 'y'), true);
    expect(l.any((e) => e['id'] == 'z'), true);
  });

  test('removed key', () {
    expect(diffObj({'k': 1}, {}), [
      {'p': ['k'], 'del': 1}
    ]);
  });

  test('eq null vs missing', () {
    expect(eq({'a': null}, {}), true);
  });
}
