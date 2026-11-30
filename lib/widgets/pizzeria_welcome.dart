// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'customer_ui.dart' show CustomerWidth;
import 'tafu_widgets.dart' show TafuPhoto;

class PizzeriaWelcome extends StatelessWidget {
  static const _heroAsset = 'assets/images/pizzeria_welcome_v2_4k.webp';

  final VoidCallback onStart;
  final String title;
  final String description;
  final String photo;

  const PizzeriaWelcome({
    super.key,
    required this.onStart,
    this.title = 'Del horno\na tu mesa',
    this.description = 'Masa artesanal, tomate y albahaca fresca.',
    this.photo = '',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canvas = theme.scaffoldBackgroundColor;
    final padding = theme.elevatedButtonTheme.style?.padding
            ?.resolve({})?.resolve(Directionality.of(context)) ??
        EdgeInsets.zero;

    return Scaffold(
      body: CustomerWidth(
        heightFactor: 1,
        child: LayoutBuilder(
          builder: (context, viewport) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: (viewport.maxHeight * .80)
                      .clamp(0, viewport.maxWidth * 1.55)
                      .roundToDouble(),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (photo.isEmpty)
                        Image.asset(
                          _heroAsset,
                          fit: BoxFit.cover,
                          semanticLabel: 'Pizza artesanal',
                        )
                      else
                        TafuPhoto(src: photo),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [canvas.withValues(alpha: 0), canvas],
                            stops: const [.68, .99],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: padding,
                  child: Column(
                    spacing: padding.top,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      if (description.isNotEmpty)
                        Text(
                          description,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: TafuColors.muted),
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: CustomerWidth(
          heightFactor: 1,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              padding.left,
              padding.top,
              padding.right,
              padding.left,
            ),
            child: ElevatedButton(
              onPressed: onStart,
              child: const Text('Ver la carta'),
            ),
          ),
        ),
      ),
    );
  }
}
