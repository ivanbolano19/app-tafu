import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../theme/tafu_theme.dart';

class TafuPageShell extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const TafuPageShell({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width <= 600 ? 14.0 : (width <= 800 ? 19.0 : 36.0);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1216),
        child: Padding(
          padding: padding ?? EdgeInsets.symmetric(horizontal: horizontal),
          child: child,
        ),
      ),
    );
  }
}

class TafuBrand extends StatelessWidget {
  final bool compact;
  final VoidCallback? onTap;

  const TafuBrand({super.key, this.compact = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width <= 600;
    final titleSize = compact ? 34.0 : (isMobile ? 42.0 : 54.0);
    final subSize = compact ? 8.5 : (isMobile ? 9.0 : 10.5);
    final lineWidth = compact ? 14.0 : (isMobile ? 10.0 : 19.0);

    return InkWell(
      onTap: onTap ?? () => Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Tafu',
              style: TafuTheme.serif(
                titleSize,
                color: TafuColors.brandInk,
                letterSpacing: -2.4,
                height: 0.9,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: lineWidth, height: 1, color: TafuColors.accentLine),
                const SizedBox(width: 6),
                Text(
                  'CARTA DIGITAL',
                  style: TextStyle(
                    fontSize: subSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.2,
                    color: TafuColors.brandInk,
                  ),
                ),
                const SizedBox(width: 6),
                Container(width: lineWidth, height: 1, color: TafuColors.accentLine),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class TafuHeader extends StatelessWidget {
  final Widget? trailing;
  final bool elevatedBg;

  const TafuHeader({super.key, this.trailing, this.elevatedBg = false});

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width <= 600;
    final content = TafuPageShell(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: isMobile ? 80 : 104),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TafuBrand(),
              if (trailing != null) Flexible(child: trailing!),
            ],
          ),
        ),
      ),
    );
    if (!elevatedBg) return content;
    return Container(
      decoration: const BoxDecoration(
        color: TafuColors.paper,
        border: Border(bottom: BorderSide(color: TafuColors.line)),
      ),
      child: content,
    );
  }
}

class TafuPhoto extends StatelessWidget {
  final String src;
  final BoxFit fit;
  final double? width;
  final double? height;
  final double borderRadius;

  const TafuPhoto({
    super.key,
    required this.src,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius = 0,
  });

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (src.isEmpty) {
      child = _placeholder();
    } else if (src.startsWith('data:')) {
      try {
        final comma = src.indexOf(',');
        final bytes = base64Decode(src.substring(comma + 1));
        child = Image.memory(
          bytes,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, __, ___) => _placeholder(),
        );
      } catch (_) {
        child = _placeholder();
      }
    } else {
      child = Image.network(
        src,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    if (borderRadius > 0) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: child,
      );
    }
    return child;
  }

  Widget _placeholder() => Container(
        width: width,
        height: height,
        color: TafuColors.placeholderBg,
        alignment: Alignment.center,
        child: const Icon(Icons.soup_kitchen_outlined, size: 38, color: TafuColors.placeholderFg),
      );
}

class TafuStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final bool disabled;

  const TafuStepper({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 20,
    required this.onChanged,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: TafuColors.borderMuted),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.remove, size: 17),
            onPressed: disabled || value <= min ? null : () => onChanged(value - 1),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 26),
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.add, size: 17),
            onPressed: disabled || value >= max ? null : () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}

class TafuFilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const TafuFilterPill({
    super.key,
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? TafuColors.green : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? TafuColors.green : TafuColors.filterBorder),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: selected ? TafuColors.onGreen : TafuColors.ink),
                const SizedBox(width: 7),
              ],
              Text(
                label,
                style: TafuTheme.serif(
                  15,
                  color: selected ? TafuColors.onGreen : TafuColors.ink,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TafuStatusBadge extends StatelessWidget {
  final String label;
  final bool positive;
  final bool danger;

  const TafuStatusBadge({
    super.key,
    required this.label,
    this.positive = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = danger
        ? TafuColors.errorBg
        : (positive ? TafuColors.savedBg : TafuColors.paperWarm);
    final fg = danger
        ? TafuColors.errorFg
        : (positive ? TafuColors.savedFg : TafuColors.ink);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class TafuNoticeBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const TafuNoticeBanner({super.key, required this.message, this.isError = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? TafuColors.errorBg : TafuColors.savedBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: isError ? TafuColors.errorFg : TafuColors.savedFg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class TafuSearchField extends StatelessWidget {
  final String value;
  final String placeholder;
  final ValueChanged<String> onChanged;

  const TafuSearchField({
    super.key,
    required this.value,
    required this.placeholder,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: value,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: placeholder,
        prefixIcon: const Icon(Icons.search, size: 20, color: TafuColors.ink),
        filled: true,
        fillColor: Colors.transparent,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: const BorderSide(color: TafuColors.borderMuted),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: const BorderSide(color: TafuColors.borderMuted),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: const BorderSide(color: TafuColors.green, width: 2),
        ),
      ),
    );
  }
}

class TafuCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const TafuCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: TafuColors.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TafuColors.line),
      ),
      padding: padding,
      child: child,
    );
  }
}
