import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'ui/login.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'ui/toast.dart';

class App extends StatelessWidget {
  final bool signedIn;
  final SignInFn? onSignIn;
  const App({super.key, required this.signedIn, this.onSignIn});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Board',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: ThemeMode.dark,
      scaffoldMessengerKey: messengerKey,
      home: signedIn ? const Shell() : LoginScreen(onSignIn: onSignIn),
    );
  }
}

Future<String?> _signIn(String email, String password) async {
  try {
    await Supabase.instance.client.auth
        .signInWithPassword(email: email, password: password);
    return null;
  } on AuthException {
    return "That email or password didn't work.";
  } catch (_) {
    return "You're offline. Sign in once while online, then it works offline.";
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  await Supabase.initialize(url: sbUrl, publishableKey: sbKey);
  runApp(const ProviderScope(child: _Root()));
}

class _Root extends StatefulWidget {
  const _Root();
  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  bool _in = Supabase.instance.client.auth.currentSession != null;

  @override
  void initState() {
    super.initState();
    Supabase.instance.client.auth.onAuthStateChange.listen((e) {
      final s = e.session != null;
      if (mounted && s != _in) setState(() => _in = s);
    });
  }

  @override
  Widget build(BuildContext context) => App(signedIn: _in, onSignIn: _signIn);
}
