import 'package:material_ui/material_ui.dart';
import '../data/store.dart';
import 'capture_bar.dart';
import 'gym_screen.dart';
import 'money_screen.dart';
import 'theme.dart';

/// Header, two text-only tabs (Gym, Money) in a swipeable PageView.
class Shell extends StatefulWidget {
  final Store? store;
  const Shell({super.key, this.store});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _pc = PageController();
  int _tab = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _go(int i) {
    _pc.animateToPage(i,
        duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  Widget _page(String title) => Center(child: Text(title, style: headStyle(size: 28)));

  Widget _tabBtn(String label, int i) {
    final on = _tab == i;
    return Expanded(
      child: InkWell(
        onTap: () => _go(i),
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: on ? C.accent : C.line, width: on ? 2 : 1),
            ),
          ),
          child: Text(label,
              key: ValueKey('tab-$label'),
              style: bodyStyle(
                  size: 15,
                  w: on ? FontWeight.w600 : FontWeight.w400,
                  color: on ? C.accent : C.muted)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (widget.store != null) CaptureBar(widget.store!),
            Expanded(
              child: PageView(
                controller: _pc,
                onPageChanged: (i) => setState(() => _tab = i),
                children: [
                  widget.store == null
                      ? _page('Gym')
                      : GymScreen(widget.store!, visible: _tab == 0),
                  widget.store == null ? _page('Money') : MoneyScreen(widget.store!),
                ],
              ),
            ),
            Row(children: [_tabBtn('Gym', 0), _tabBtn('Money', 1)]),
          ],
        ),
      ),
    );
  }
}
