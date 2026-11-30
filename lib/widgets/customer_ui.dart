import 'dart:ui' show ImageFilter;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'tafu_widgets.dart';

const customerCanvas = Color(0xFFFCFBFA);
const customerSurface = Color(0xFFFFFFFF);
const customerInk = Color(0xFF20292A);
const customerMuted = Color(0xFF5F6664);
const customerLine = Color(0xFFE9E4E1);
const customerAccent = Color(0xFFB84325);
const customerTint = Color(0xFFFAE9E0);

TextStyle customerTitle(double size) => TextStyle(
      color: customerInk,
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.035 * size,
      height: 1.08,
    );

ThemeData customerTheme(BuildContext context) {
  final base = Theme.of(context);
  return base.copyWith(
    scaffoldBackgroundColor: customerCanvas,
    colorScheme: base.colorScheme.copyWith(
      primary: customerAccent,
      onPrimary: Colors.white,
      surface: customerCanvas,
      onSurface: customerInk,
    ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: customerCanvas,
      foregroundColor: customerInk,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
          color: customerInk, fontSize: 17, fontWeight: FontWeight.w800),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: customerInk,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: customerSurface,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: customerLine)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: customerLine)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: customerAccent, width: 2)),
    ),
  );
}

Duration customerMotion(BuildContext context, int milliseconds) => Duration(
    milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : milliseconds);

Route<void> customerRoute(BuildContext context, WidgetBuilder builder) {
  final theme = customerTheme(context);
  return PageRouteBuilder<void>(
    transitionDuration: customerMotion(context, 330),
    reverseTransitionDuration: customerMotion(context, 250),
    pageBuilder: (context, _, __) =>
        Theme(data: theme, child: Builder(builder: builder)),
    transitionsBuilder: (context, animation, _, child) {
      final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: curved
              .drive(Tween(begin: const Offset(.06, 0), end: Offset.zero)),
          child: child,
        ),
      );
    },
  );
}

class CustomerWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final double? heightFactor;

  const CustomerWidth(
      {super.key, required this.child, this.maxWidth = 620, this.heightFactor});

  @override
  Widget build(BuildContext context) => Center(
        heightFactor: heightFactor,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: SizedBox(width: double.infinity, child: child),
        ),
      );
}

class CustomerFooter extends StatelessWidget {
  final Widget child;

  const CustomerFooter({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Material(
        color: customerCanvas,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: CustomerWidth(heightFactor: 1, child: child),
        ),
      );
}

class CustomerPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const CustomerPanel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(15)});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: customerSurface,
          border: Border.all(color: customerLine),
          borderRadius: BorderRadius.circular(18),
        ),
        child: child,
      );
}

class CustomerChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  const CustomerChoice(
      {super.key,
      required this.label,
      required this.selected,
      required this.onPressed});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: selected ? Colors.white : customerInk,
            backgroundColor: selected ? customerAccent : customerSurface,
            side: BorderSide(color: selected ? customerAccent : customerLine),
            minimumSize: const Size(56, 46),
            shape: const StadiumBorder(),
          ).copyWith(animationDuration: customerMotion(context, 180)),
          child: Text(label, textAlign: TextAlign.center),
        ),
      );
}

class PizzaPhoto extends StatelessWidget {
  final String src;
  static final _shadow = ImageFilter.blur(sigmaX: 9, sigmaY: 6);

  const PizzaPhoto({super.key, required this.src});

  @override
  Widget build(BuildContext context) {
    if (src.isEmpty) {
      return const Center(
          child:
              Icon(Icons.local_pizza_outlined, color: customerMuted, size: 35));
    }
    return Stack(fit: StackFit.expand, children: [
      Align(
        alignment: const Alignment(0, .82),
        child: FractionallySizedBox(
          widthFactor: .63,
          heightFactor: .07,
          child: ImageFiltered(
            imageFilter: _shadow,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0x2639241D),
                borderRadius: BorderRadius.all(Radius.circular(99)),
              ),
            ),
          ),
        ),
      ),
      TafuPhoto(src: src, fit: BoxFit.contain),
    ]);
  }
}
