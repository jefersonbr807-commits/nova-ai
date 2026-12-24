import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/nova_theme.dart';
import 'screens/chat_screen.dart';
import 'state/chat_controller.dart';
import 'widgets/nova_logo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const NovaAiApp());
}

class NovaAiApp extends StatefulWidget {
  const NovaAiApp({super.key});

  @override
  State<NovaAiApp> createState() => _NovaAiAppState();
}

class _NovaAiAppState extends State<NovaAiApp> {
  final _controller = ChatController();

  @override
  void initState() {
    super.initState();
    _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'NOVA AI',
          debugShowCheckedModeBanner: false,
          theme: NovaTheme.light(),
          darkTheme: NovaTheme.dark(),
          themeMode: _controller.settings.themeMode,
          home: _controller.isInitialized
              ? ChatScreen(controller: _controller)
              : const _SplashScreen(),
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NovaColors.dark.background,
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NovaLogo(size: 76, animate: true),
            SizedBox(height: 18),
            Text(
              'NOVA AI',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.0,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
