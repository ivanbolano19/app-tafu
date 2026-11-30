// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'screens/directory_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/restaurant_screen.dart';
import 'theme/tafu_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  runApp(const TafuApp());
}

class TafuApp extends StatelessWidget {
  const TafuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tafu · Carta digital',
      debugShowCheckedModeBanner: false,
      theme: TafuTheme.build(),
      onGenerateRoute: _onGenerateRoute,
    );
  }

  static Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final uri = Uri.tryParse(settings.name ?? '/') ?? Uri(path: '/');
    final path = uri.path.endsWith('/') && uri.path.length > 1
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;

    // 1. Carta por enlace /carta/<slug>
    final menuMatch = RegExp(r'^/carta/([a-z0-9-]+)$').firstMatch(path);
    if (menuMatch != null) {
      final slug = menuMatch.group(1)!;
      final mesa = (uri.queryParameters['mesa'] ?? '').trim();
      final fromQr = uri.queryParameters['origen'] == 'qr';
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => MenuScreen(
          slug: slug,
          initialTable: mesa.length > 12 ? mesa.substring(0, 12) : mesa,
          fromQr: fromQr,
        ),
      );
    }

    // 2. Soporte de enlace heredado /?restaurante=<slug>
    final legacySlug = uri.queryParameters['restaurante'] ?? '';
    if (path == '/' && RegExp(r'^[a-z0-9-]+$').hasMatch(legacySlug)) {
      final mesa = (uri.queryParameters['mesa'] ?? '').trim();
      final fromQr = uri.queryParameters['origen'] == 'qr';
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => MenuScreen(
          slug: legacySlug,
          initialTable: mesa.length > 12 ? mesa.substring(0, 12) : mesa,
          fromQr: fromQr,
        ),
      );
    }

    // 3. Panel del restaurante (/restaurante o /admin)
    if (path == '/restaurante' || path == '/admin') {
      final initialRegister = uri.queryParameters.containsKey('registro');
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => RestaurantScreen(initialRegister: initialRegister),
      );
    }

    // 4. Portada / directorio público
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => const DirectoryScreen(),
    );
  }
}
