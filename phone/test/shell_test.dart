import 'package:flutter_test/flutter_test.dart';
import 'package:phone/main.dart';

void main() {
  testWidgets('signed out shows Sign in', (t) async {
    await t.pumpWidget(const App(signedIn: false));
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('signed in shows Gym, Money and Diet', (t) async {
    await t.pumpWidget(const App(signedIn: true));
    expect(find.text('Gym'), findsWidgets);
    expect(find.text('Money'), findsWidgets);
    expect(find.text('Diet'), findsWidgets);
  });
}
