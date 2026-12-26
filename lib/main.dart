import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'agent/controller.dart';
import 'settings/settings.dart';
import 'ui/chat.dart';
import 'ui/motion.dart';

Future<void> main() async {
  MotionBinding();
  try {
    final controller = AgentController(
      (await getApplicationSupportDirectory()).path,
      await Settings.load(),
    );
    await controller.init();
    runApp(
      MaterialApp(
        title: 'dsh',
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        home: Chat(controller),
      ),
    );
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(child: Center(child: Text('Could not open dsh. $e'))),
        ),
      ),
    );
  }
}

ThemeData theme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xff4b67b4),
    brightness: brightness,
    primary: brightness == Brightness.light
        ? const Color(0xff4b67b4)
        : const Color(0xff97b1f0),
  ),
);
