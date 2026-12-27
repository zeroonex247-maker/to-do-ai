import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController();
  await controller.hydrate();
  runApp(TodoAiApp(controller: controller));
}

class TodoAiApp extends StatefulWidget {
  final AppController? controller;
  const TodoAiApp({super.key, this.controller});

  @override
  State<TodoAiApp> createState() => _TodoAiAppState();
}

class _TodoAiAppState extends State<TodoAiApp> {
  late final AppController _controller = widget.controller ?? AppController();

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final isDark = _controller.themeKey == 'dark';
        final overlay = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarColor: isDark
              ? const Color(0xFF22201D)
              : (_controller.themeKey == 'sage'
                  ? const Color(0xFFFBFCFA)
                  : const Color(0xFFFFFFFF)),
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        );

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay,
          child: MaterialApp(
            title: 'To-Do AI',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(_controller.themeKey),
            home: _controller.isAuthenticated
                ? HomeScreen(controller: _controller)
                : AuthScreen(controller: _controller),
          ),
        );
      },
    );
  }
}
