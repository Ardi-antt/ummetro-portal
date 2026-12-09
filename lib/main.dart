import 'package:material_ui/material_ui.dart';

import 'config/portal_config.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  runApp(const UmmetroPortalApp());
}

class UmmetroPortalApp extends StatelessWidget {
  const UmmetroPortalApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF0E6B47);

    return MaterialApp(
      title: PortalConfig.appName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
