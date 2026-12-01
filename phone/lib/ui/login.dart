import 'package:material_ui/material_ui.dart';
import 'glass.dart';
import 'theme.dart';

/// Returns null on success or the message line to show.
typedef SignInFn = Future<String?> Function(String email, String password);

class LoginScreen extends StatefulWidget {
  final SignInFn? onSignIn;
  const LoginScreen({super.key, this.onSignIn});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String _msg = '';
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final fn = widget.onSignIn;
    if (fn == null || _busy) return;
    setState(() {
      _busy = true;
      _msg = '';
    });
    final r = await fn(_email.text.trim(), _pass.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = r ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Glass(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Board', style: headStyle(size: 28)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(hintText: 'Email'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _pass,
                      obscureText: true,
                      onSubmitted: (_) => _go(),
                      decoration: const InputDecoration(hintText: 'Password'),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _busy ? null : _go,
                      child: const Text('Sign in'),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: Text(_msg,
                          style: bodyStyle(size: 13, color: C.bad)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
