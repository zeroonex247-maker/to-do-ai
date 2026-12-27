import 'package:material_ui/material_ui.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class AuthScreen extends StatefulWidget {
  final AppController controller;
  const AuthScreen({super.key, required this.controller});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isRegister = false;
  bool obscure = true;
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  @override
  void dispose() {
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final c = widget.controller;
    if (isRegister) {
      await c.register(nameCtrl.text, emailCtrl.text, passCtrl.text);
    } else {
      await c.login(emailCtrl.text, passCtrl.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = widget.controller;

    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: p.accent,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          color: p.onAccent,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'To-Do AI',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: p.inkPrimary,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              'Calm tasks. Unbreakable consistency.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          key: const Key('intro_theme_toggle'),
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => c.setTheme(
                            c.themeKey == 'dark' ? 'light' : 'dark',
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: p.borderSubtle),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  c.themeKey == 'dark'
                                      ? Icons.dark_mode_rounded
                                      : Icons.light_mode_rounded,
                                  size: 16,
                                  color: p.accent,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  c.themeKey == 'dark' ? 'Dark' : 'Light',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: p.inkPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(
                    isRegister
                        ? 'Create your focused workspace'
                        : 'Welcome back',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: p.inkPrimary,
                      letterSpacing: -0.7,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sync tasks across devices, track daily streaks, and protect your rhythm.',
                    style: TextStyle(fontSize: 14, color: p.inkSecondary),
                  ),
                  const SizedBox(height: 22),
                  EditorialCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isRegister) ...[
                          TextField(
                            controller: nameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Your name',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            prefixIcon: Icon(Icons.mail_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: passCtrl,
                          obscureText: obscure,
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => obscure = !obscure),
                              icon: Icon(
                                obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                        if (c.errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: p.highSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              c.errorMessage!,
                              style: TextStyle(
                                color: p.danger,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: c.loading ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor: p.onAccent,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: c.loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  isRegister ? 'Create Account' : 'Sign In',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Google Sign-In requires GOOGLE_CLIENT_ID on your backend & OAuth SHA-1 in Play Console. Try Instant Preview below!',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.g_mobiledata_rounded, size: 26),
                          label: const Text('Continue with Google'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(color: p.borderStrong),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () {
                            c.clearError();
                            setState(() => isRegister = !isRegister);
                          },
                          child: Text(
                            isRegister
                                ? 'Already have an account? Sign in'
                                : 'New here? Create an account',
                            style: TextStyle(color: p.accent),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  EditorialCard(
                    onTap: c.enterOfflineDemo,
                    color: p.surfaceSubtle,
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.lowSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.rocket_launch_rounded,
                              color: p.low, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Try Instant Preview (Offline)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.inkPrimary,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Explore all tasks, heatmap, habits & Pro billing locally',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded,
                            size: 14, color: p.inkTertiary),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
