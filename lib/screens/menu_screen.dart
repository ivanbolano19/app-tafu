import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/tafu_repository.dart';
import '../models/tafu_models.dart';
import '../utils/formatters.dart';
import '../widgets/customer_ui.dart';
import '../widgets/pizzeria_welcome.dart';
import '../widgets/tafu_widgets.dart';
import 'checkout_dialog.dart';
import 'product_detail_dialog.dart';

class MenuScreen extends StatefulWidget {
  final String slug;
  final String initialTable;
  final bool fromQr;

  const MenuScreen({
    super.key,
    required this.slug,
    this.initialTable = '',
    this.fromQr = false,
  });

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  RestaurantData? _restaurant;
  String _category = 'all';
  Map<String, int> _cart = {};
  bool _showWelcome = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final repo = TafuRepository.instance;
    final savedCart = await repo.loadCart(widget.slug);
    final showWelcome = savedCart.isEmpty &&
        widget.initialTable.isEmpty &&
        !widget.fromQr &&
        !await repo.hasOpenedMenu(widget.slug);
    if (!mounted) return;
    setState(() {
      _cart = savedCart;
      _showWelcome = showWelcome;
    });
    await _refresh();
  }

  void _enterMenu() {
    setState(() => _showWelcome = false);
    unawaited(TafuRepository.instance.rememberOpenedMenu(widget.slug));
  }

  Future<void> _refresh() async {
    try {
      final data = await TafuRepository.instance.getPublicMenu(widget.slug);
      if (mounted) {
        setState(() {
          _restaurant = data;
          _error = '';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _setQuantity(String key, int quantity) {
    final next = Map<String, int>.from(_cart);
    if (quantity > 0) {
      next[key] = quantity.clamp(1, 20);
    } else {
      next.remove(key);
    }
    setState(() => _cart = next);
    unawaited(TafuRepository.instance.saveCart(widget.slug, next));
  }

  void _clearCart() {
    setState(() => _cart = {});
    unawaited(TafuRepository.instance.saveCart(widget.slug, {}));
  }

  List<CartLine> _lines(RestaurantData restaurant) => [
        for (final dish in restaurant.dishes)
          for (final variant in dish.opciones)
            if (_cart[productKey(dish.id, variant.id)] case final int quantity)
              CartLine(
                  dish: dish,
                  variant: variant,
                  key: productKey(dish.id, variant.id),
                  quantity: quantity),
      ];

  void _openProduct(Dish dish) {
    _searchFocus.unfocus();
    Navigator.of(context).push(customerRoute(
        context,
        (_) => ProductDetailPage(
              dish: dish,
              cart: _cart,
              onAdd: (key, quantity) =>
                  _setQuantity(key, (_cart[key] ?? 0) + quantity),
            )));
  }

  void _openCart(RestaurantData restaurant) {
    _searchFocus.unfocus();
    Navigator.of(context).push(customerRoute(
        context,
        (_) => StatefulBuilder(
              builder: (context, rebuild) {
                final lines = _lines(_restaurant ?? restaurant);
                return CheckoutPage(
                  restaurant: _restaurant ?? restaurant,
                  lines: lines,
                  total: lines.fold(0,
                      (sum, line) => sum + line.variant.precio * line.quantity),
                  initialTable: widget.initialTable,
                  fromQr: widget.fromQr,
                  onSetQuantity: (key, quantity) {
                    _setQuantity(key, quantity);
                    rebuild(() {});
                  },
                  onClearCart: () {
                    _clearCart();
                    rebuild(() {});
                  },
                  onRefreshMenu: () async {
                    await _refresh();
                    if (context.mounted) rebuild(() {});
                  },
                );
              },
            )));
  }

  void _scrollToTop() {
    if (!_scroll.hasClients) return;
    final duration = customerMotion(context, 240);
    if (duration == Duration.zero) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: duration, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final restaurant = _restaurant;
    if (restaurant == null) {
      return Scaffold(
        backgroundColor: customerCanvas,
        body: SafeArea(
            child: Center(
          child: _error.isEmpty
              ? const CircularProgressIndicator(
                  semanticsLabel: 'Cargando la carta', color: customerAccent)
              : Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TafuNoticeBanner(message: _error, isError: true),
                    TextButton(
                        onPressed: _refresh, child: const Text('Reintentar')),
                  ]),
                ),
        )),
      );
    }

    final mobile = MediaQuery.sizeOf(context).width < 650;
    final appTheme = Theme.of(context);
    return Theme(
      data: customerTheme(context),
      child: AnimatedSwitcher(
        duration: customerMotion(context, 280),
        layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
        child: mobile && _showWelcome
            ? Theme(
                key: const ValueKey('entrada'),
                data: appTheme,
                child: PizzeriaWelcome(
                  onStart: _enterMenu,
                  title: restaurant.name,
                  description: restaurant.description,
                  photo: restaurant.image,
                ),
              )
            : _catalog(restaurant, mobile),
      ),
    );
  }

  Widget _catalog(RestaurantData restaurant, bool mobile) {
    final lines = _lines(restaurant);
    final count = lines.fold(0, (sum, line) => sum + line.quantity);
    final term = cleanText(_search.text);
    final location = [restaurant.location, restaurant.city]
        .where((text) => text.isNotEmpty)
        .join(' · ');
    final dishesByCategory = <String, List<Dish>>{};
    for (final dish in restaurant.dishes.where((dish) => dish.available)) {
      (dishesByCategory[dish.category] ??= []).add(dish);
    }
    final visibleDishes = [
      for (final category in restaurant.categories)
        for (final dish in dishesByCategory[category.id] ?? const <Dish>[])
          if (term.isNotEmpty
              ? cleanText('${dish.name} ${dish.description} ${category.name}')
                  .contains(term)
              : _category == 'all' || category.id == _category)
            dish,
    ];

    return Scaffold(
      key: const ValueKey('carta'),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
                child: CustomerWidth(
              maxWidth: 1040,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        if (restaurant.image.isNotEmpty) ...[
                          TafuPhoto(
                              src: restaurant.image,
                              width: 46,
                              height: 46,
                              borderRadius: 13),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(restaurant.name,
                                  style: customerTitle(22),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis),
                              if (location.isNotEmpty)
                                Text(location,
                                    style:
                                        const TextStyle(color: customerMuted),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                            ])),
                        if (widget.initialTable.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          TafuStatusBadge(label: 'Mesa ${widget.initialTable}'),
                        ],
                      ]),
                      const SizedBox(height: 22),
                      Text('La carta', style: customerTitle(mobile ? 38 : 48)),
                      if (restaurant.description.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(restaurant.description,
                            style: const TextStyle(
                                color: customerMuted, height: 1.35)),
                      ],
                      if (restaurant.hours.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(restaurant.hours,
                            style: const TextStyle(
                                color: customerMuted, height: 1.35)),
                      ],
                      const SizedBox(height: 17),
                      TextField(
                        controller: _search,
                        focusNode: _searchFocus,
                        onChanged: (_) => setState(() {}),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: customerMuted),
                          hintText: 'Buscar pizza',
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Borrar búsqueda',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () => setState(_search.clear),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _categoryButton(
                                'all', 'Todos', Icons.grid_view_rounded),
                            for (final category in restaurant.categories) ...[
                              const SizedBox(width: 8),
                              _categoryButton(category.id, category.name,
                                  Icons.local_pizza_outlined,
                                  image: dishesByCategory[category.id]
                                      ?.where((dish) => dish.image.isNotEmpty)
                                      .firstOrNull
                                      ?.image),
                            ],
                          ],
                        ),
                      ),
                    ]),
              ),
            )),
            SliverToBoxAdapter(
                child: CustomerWidth(
              maxWidth: 1040,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: AnimatedSwitcher(
                  duration: customerMotion(context, 240),
                  layoutBuilder: (child, _) => child ?? const SizedBox.shrink(),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: animation.drive(Tween(
                          begin: const Offset(0, .025), end: Offset.zero)),
                      child: child,
                    ),
                  ),
                  child: visibleDishes.isEmpty
                      ? Padding(
                          key: ValueKey((term, _category)),
                          padding: const EdgeInsets.symmetric(vertical: 34),
                          child: Text(term.isEmpty
                              ? 'La pizzería todavía no tiene productos disponibles.'
                              : 'No encontramos resultados para esa búsqueda.'),
                        )
                      : LayoutBuilder(
                          key: ValueKey((term, _category)),
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth < 320
                                ? 1
                                : constraints.maxWidth < 540
                                    ? 2
                                    : constraints.maxWidth < 800
                                        ? 3
                                        : 4;
                            return GridView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                mainAxisExtent: columns == 1 ? 238 : 253,
                              ),
                              itemCount: visibleDishes.length,
                              itemBuilder: (_, index) {
                                final dish = visibleDishes[index];
                                return _DishCard(
                                    dish: dish,
                                    onTap: () => _openProduct(dish));
                              },
                            );
                          }),
                ),
              ),
            )),
            const SliverToBoxAdapter(child: SizedBox(height: 94)),
          ],
        ),
      ),
      extendBody: true,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        child: Center(
          heightFactor: 1,
          child: Material(
            color: customerInk,
            borderRadius: BorderRadius.circular(22),
            elevation: 8,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Carta',
                  color: Colors.white,
                  style: IconButton.styleFrom(backgroundColor: customerAccent),
                  onPressed: _scrollToTop,
                  icon: const Icon(Icons.local_pizza_outlined),
                ),
                IconButton(
                  tooltip: 'Buscar',
                  color: Colors.white,
                  onPressed: () {
                    _scrollToTop();
                    _searchFocus.requestFocus();
                  },
                  icon: const Icon(Icons.search_rounded),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => _openCart(restaurant),
                  icon: const Icon(Icons.shopping_bag_outlined, size: 19),
                  label: AnimatedSwitcher(
                    duration: customerMotion(context, 230),
                    child: Text('Mi pedido ($count)', key: ValueKey(count)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryButton(String id, String name, IconData icon,
      {String? image}) {
    final selected = _category == id && _search.text.trim().isEmpty;
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: () {
          _searchFocus.unfocus();
          setState(() {
            _search.clear();
            _category = id;
          });
        },
        style: TextButton.styleFrom(
          foregroundColor: selected ? customerAccent : customerInk,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Column(children: [
          AnimatedContainer(
            duration: customerMotion(context, 210),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: selected ? customerTint : customerSurface,
              shape: BoxShape.circle,
              border:
                  Border.all(color: selected ? customerAccent : customerLine),
            ),
            child: image == null
                ? Icon(icon, size: 22)
                : Padding(
                    padding: const EdgeInsets.all(6),
                    child: TafuPhoto(
                        src: image, fit: BoxFit.contain, borderRadius: 30),
                  ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 105),
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
          ),
        ]),
      ),
    );
  }
}

class _DishCard extends StatelessWidget {
  final Dish dish;
  final VoidCallback onTap;

  const _DishCard({required this.dish, required this.onTap});

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          top: 24,
          child: DecoratedBox(
              decoration: BoxDecoration(
            color: customerSurface,
            border: Border.all(color: customerLine),
            borderRadius: BorderRadius.circular(22),
          )),
        ),
        Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Hero(
                        tag: 'dish-${dish.id}',
                        child: PizzaPhoto(src: dish.image),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(dish.name,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    Row(children: [
                      Expanded(
                          child: Text(
                        '${dish.variantes.isEmpty ? '' : 'Desde '}${formatCop(dish.precioDesde)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, color: customerAccent),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      )),
                      IconButton.filledTonal(
                        onPressed: onTap,
                        tooltip: 'Ver ${dish.name}',
                        icon: const Icon(Icons.add_rounded, size: 21),
                        style: IconButton.styleFrom(
                            backgroundColor: customerTint,
                            foregroundColor: customerAccent),
                      ),
                    ]),
                  ]),
            ),
          ),
        ),
      ]);
}
