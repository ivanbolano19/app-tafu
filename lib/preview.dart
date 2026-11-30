// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'widgets/pizzeria_welcome.dart';

void main() => runApp(const WelcomePreview());

class WelcomePreview extends StatelessWidget {
  const WelcomePreview({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Tafu · Portada',
        debugShowCheckedModeBanner: false,
        theme: TafuTheme.build(),
        home: Builder(
          builder: (context) => PizzeriaWelcome(
            onStart: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Vista previa de la portada')),
            ),
          ),
        ),
      );
}
