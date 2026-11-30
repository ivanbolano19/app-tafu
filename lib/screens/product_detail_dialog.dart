// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/tafu_models.dart';
import '../utils/formatters.dart';
import '../widgets/customer_ui.dart';
import '../widgets/tafu_widgets.dart';

class ProductDetailPage extends StatefulWidget {
  final Dish dish;
  final Map<String, int> cart;
  final void Function(String key, int quantity) onAdd;

  const ProductDetailPage(
      {super.key, required this.dish, required this.cart, required this.onAdd});

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage>
    with TickerProviderStateMixin {
  final _scene = GlobalKey();
  final _picture = GlobalKey();
  final _addButton = GlobalKey();
  late final _flight = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520));
  late final _hover = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2100));
  int _variantIndex = 0;
  int _quantity = 1;
  bool _adding = false;
  Rect? _from;
  Rect? _to;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.dish.image.isEmpty || MediaQuery.disableAnimationsOf(context)) {
      _hover.stop();
      _hover.value = 0;
    } else if (!_hover.isAnimating) {
      _hover.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _hover.dispose();
    _flight.dispose();
    super.dispose();
  }

  Future<void> _add(String key, int quantity) async {
    if (_adding) return;
    final scene = _scene.currentContext?.findRenderObject() as RenderBox?;
    final photo = _picture.currentContext?.findRenderObject() as RenderBox?;
    final button = _addButton.currentContext?.findRenderObject() as RenderBox?;
    if (widget.dish.image.isNotEmpty &&
        customerMotion(context, 520) != Duration.zero &&
        scene != null &&
        photo != null &&
        button != null) {
      final start = photo.localToGlobal(Offset.zero, ancestor: scene);
      final end = button.localToGlobal(button.size.center(Offset.zero),
          ancestor: scene);
      setState(() {
        _adding = true;
        _from = start & photo.size;
        _to = Rect.fromCenter(center: end, width: 25, height: 25);
      });
      try {
        await _flight.forward().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted) return;
    widget.onAdd(key, quantity);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final dish = widget.dish;
    final variants = dish.opciones;
    final variant = variants[_variantIndex];
    final key = productKey(dish.id, variant.id);
    final remaining = 20 - (widget.cart[key] ?? 0);
    final quantity = remaining > 0 ? _quantity.clamp(1, remaining) : 1;

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle'), centerTitle: true),
      body: Stack(
        key: _scene,
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            ignoring: _adding,
            child: Column(children: [
              Expanded(
                  child: SingleChildScrollView(
                child: CustomerWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 25),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(dish.name, style: customerTitle(36)),
                          const SizedBox(height: 10),
                          AnimatedSwitcher(
                            duration: customerMotion(context, 180),
                            child: Text(
                              formatCop(variant.precio),
                              key: ValueKey(variant.precio),
                              style: customerTitle(25)
                                  .copyWith(color: customerAccent),
                            ),
                          ),
                          const SizedBox(height: 17),
                          Align(
                            alignment: Alignment.centerRight,
                            child:
                                LayoutBuilder(builder: (context, constraints) {
                              final size = (constraints.maxWidth * .84)
                                  .clamp(150.0, 340.0);
                              return SizedBox(
                                width: size,
                                height: size,
                                child: Opacity(
                                  opacity: _adding ? 0 : 1,
                                  child: Hero(
                                    tag: 'dish-${dish.id}',
                                    child: TweenAnimationBuilder<double>(
                                      duration: customerMotion(context, 340),
                                      curve: Curves.easeOutCubic,
                                      tween: Tween(
                                          end: _variantIndex
                                              .clamp(0, 4)
                                              .toDouble()),
                                      builder: (context, change, child) =>
                                          Transform.scale(
                                        scale: 1 + change * .032,
                                        child: Transform.rotate(
                                            angle: change * .085, child: child),
                                      ),
                                      child: AnimatedBuilder(
                                        animation: _hover,
                                        builder: (context, child) =>
                                            Transform.translate(
                                          offset: Offset(
                                              0,
                                              -7 *
                                                  Curves.easeInOut
                                                      .transform(_hover.value)),
                                          child: child,
                                        ),
                                        child: SizedBox.expand(
                                            key: _picture,
                                            child: PizzaPhoto(src: dish.image)),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                          if (dish.variantes.isNotEmpty) ...[
                            const SizedBox(height: 17),
                            Text('Elige el tamaño o la variante',
                                style: customerTitle(17)),
                            const SizedBox(height: 9),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final (index, option) in variants.indexed)
                                CustomerChoice(
                                  label: option.nombre,
                                  selected: _variantIndex == index,
                                  onPressed: () => setState(() {
                                    _variantIndex = index;
                                    _quantity = 1;
                                  }),
                                ),
                            ]),
                          ],
                          if (dish.description.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Text(dish.description,
                                style: const TextStyle(
                                    color: customerMuted,
                                    fontSize: 15,
                                    height: 1.5)),
                          ],
                          if (remaining <= 0) ...[
                            const SizedBox(height: 17),
                            const Text('Ya agregaste el máximo de esta opción.',
                                style: TextStyle(color: customerMuted)),
                          ],
                        ]),
                  ),
                ),
              )),
              CustomerFooter(
                child: Row(children: [
                  if (remaining > 0) ...[
                    TafuStepper(
                        value: quantity,
                        min: 1,
                        max: remaining,
                        onChanged: (value) =>
                            setState(() => _quantity = value)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton.icon(
                      key: _addButton,
                      onPressed:
                          remaining <= 0 ? null : () => _add(key, quantity),
                      icon: const Icon(Icons.shopping_bag_outlined, size: 19),
                      label: const Text('Agregar al pedido'),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
          if (_adding)
            AnimatedBuilder(
              animation: _flight,
              builder: (context, child) {
                final phase = Curves.easeInOutCubic.transform(_flight.value);
                final rect = Rect.lerp(_from!, _to!, phase)!;
                return Stack(children: [
                  Positioned.fill(
                    child: ColoredBox(
                        color: customerCanvas.withValues(
                            alpha: .64 * (1 - _flight.value))),
                  ),
                  Positioned.fromRect(
                    rect: rect,
                    child: Transform.rotate(angle: phase * .38, child: child),
                  ),
                ]);
              },
              child: TafuPhoto(
                  src: dish.image, fit: BoxFit.contain, borderRadius: 999),
            ),
        ],
      ),
    );
  }
}
