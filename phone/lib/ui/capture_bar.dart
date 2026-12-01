import 'package:material_ui/material_ui.dart';
import '../data/store.dart';
import '../domain/dates.dart';
import 'sheet.dart';
import 'theme.dart';
import 'toast.dart';

const _kinds = [
  ['Idea', 'idea'],
  ['Reflection', 'reflection'],
  ['Insight', 'insight'],
  ['Task note', 'task'],
  ['LinkedIn', 'linkedin'],
];

/// One row on top of both tabs: text field and Add. Hold Add to pick a kind.
class CaptureBar extends StatefulWidget {
  final Store store;
  final DateTime Function() clock;
  const CaptureBar(this.store, {super.key, this.clock = DateTime.now});

  @override
  State<CaptureBar> createState() => _CaptureBarState();
}

class _CaptureBarState extends State<CaptureBar> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save(String kind) {
    final text = _c.text.trim();
    if (text.isEmpty) return;
    final n = widget.clock();
    final ms = n.millisecondsSinceEpoch;
    final today = iso(n);
    if (kind == 'idea') {
      widget.store.write('notes', b36(ms) + rnd(6), {
        'text': text,
        'type': 'idea',
        'status': 'inbox',
        'created': ms,
        'date': today,
        'review': nextFriday(today),
        'n': 0,
      });
      toast('Idea captured. Back to your day');
    } else {
      widget.store.write('voice', 't${b36(ms)}', {
        'date': today,
        'at': ms,
        'kind': kind,
        'secs': 0,
        'text': text,
      });
      toast('Saved');
    }
    _c.clear();
  }

  Future<void> _pick() async {
    if (_c.text.trim().isEmpty) return;
    final k = await showGlassSheet<String>(context, builder: (ctx) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Save as', style: headStyle(size: 18)),
          ),
          for (final k in _kinds)
            InkWell(
              onTap: () => Navigator.pop(ctx, k[1]),
              child: Container(
                height: 48,
                alignment: Alignment.centerLeft,
                child: Text(k[0], style: bodyStyle(size: 16)),
              ),
            ),
        ],
      );
    });
    if (k != null) _save(k);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(children: [
        Expanded(
          child: TextField(
            key: const Key('cap-field'),
            controller: _c,
            textDirection: null,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save('idea'),
            style: bodyStyle(),
            decoration: const InputDecoration(
              hintText: 'Capture a thought',
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onLongPress: _pick,
          child: FilledButton(
            onPressed: () => _save('idea'),
            child: const Text('Add'),
          ),
        ),
      ]),
    );
  }
}
