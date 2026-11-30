// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/tafu_models.dart';
import '../theme/tafu_theme.dart';
import '../utils/formatters.dart';
import '../widgets/photo_input_widget.dart';
import '../widgets/restaurant_task_card.dart';
import '../widgets/tafu_widgets.dart';

class CatalogTab extends StatefulWidget {
  final RestaurantData restaurant;
  final bool busy;
  final Future<bool> Function({
    String? id,
    required String name,
    required String description,
    required String category,
    required int price,
    required String sku,
    required String taxType,
    required int taxRate,
    required List<DishVariant> variantes,
    required String image,
    required bool available,
  }) onSaveDish;
  final Future<bool> Function({String? id, required String name})
      onSaveCategory;
  final Future<void> Function(String id, String direction) onMoveCategory;

  const CatalogTab({
    super.key,
    required this.restaurant,
    required this.busy,
    required this.onSaveDish,
    required this.onSaveCategory,
    required this.onMoveCategory,
  });

  @override
  State<CatalogTab> createState() => _CatalogTabState();
}

class _EditableVariant {
  String id;
  final TextEditingController nombre;
  final TextEditingController precio;
  final TextEditingController sku;

  _EditableVariant({
    this.id = '',
    String nombreText = '',
    String precioText = '',
    String skuText = '',
  })  : nombre = TextEditingController(text: nombreText),
        precio = TextEditingController(text: precioText),
        sku = TextEditingController(text: skuText);

  void dispose() {
    nombre.dispose();
    precio.dispose();
    sku.dispose();
  }
}

class _CatalogTabState extends State<CatalogTab> {
  bool _editingDish = false;
  bool _showCategories = false;
  String? _dishId;
  final _dishFormKey = GlobalKey<FormState>();
  final _dishNameCtrl = TextEditingController();
  final _dishPriceCtrl = TextEditingController();
  final _dishSkuCtrl = TextEditingController();
  final _dishDescCtrl = TextEditingController();
  final _dishTaxPctCtrl = TextEditingController();
  String _dishCategory = '';
  String _dishTaxType = 'ninguno';
  String _dishImage = '';
  bool _dishAvailable = true;
  final List<_EditableVariant> _variants = [];
  bool _uploading = false;

  String? _catId;
  final _catNameCtrl = TextEditingController();

  @override
  void dispose() {
    _dishNameCtrl.dispose();
    _dishPriceCtrl.dispose();
    _dishSkuCtrl.dispose();
    _dishDescCtrl.dispose();
    _dishTaxPctCtrl.dispose();
    _catNameCtrl.dispose();
    for (final v in _variants) {
      v.dispose();
    }
    super.dispose();
  }

  void _openDishEditor([Dish? dish]) {
    Scrollable.maybeOf(context)?.position.jumpTo(0);
    for (final v in _variants) {
      v.dispose();
    }
    _variants.clear();
    setState(() {
      _editingDish = true;
      _dishId = dish?.id;
      _dishNameCtrl.text = dish?.name ?? '';
      _dishPriceCtrl.text = dish != null ? '${dish.price}' : '';
      _dishSkuCtrl.text = dish?.sku ?? '';
      _dishDescCtrl.text = dish?.description ?? '';
      _dishCategory = dish?.category ??
          (widget.restaurant.categories.isNotEmpty
              ? widget.restaurant.categories.first.id
              : '');
      _dishTaxType = dish?.taxType ?? 'ninguno';
      _dishTaxPctCtrl.text = dish != null && dish.taxRate > 0
          ? (dish.taxRate / 100).toString()
          : '';
      _dishImage = dish?.image ?? '';
      _dishAvailable = dish?.available ?? true;
      if (dish != null) {
        for (final v in dish.variantes) {
          _variants.add(_EditableVariant(
            id: v.id,
            nombreText: v.nombre,
            precioText: '${v.precio}',
            skuText: v.sku,
          ));
        }
      }
    });
  }

  Future<void> _submitDish() async {
    if (widget.busy || _uploading) return;
    if (!(_dishFormKey.currentState?.validate() ?? false)) return;
    final parsedVariants = _variants
        .map((v) => DishVariant(
              id: v.id,
              nombre: v.nombre.text.trim(),
              sku: v.sku.text.trim(),
              precio: int.tryParse(v.precio.text.trim()) ?? 0,
            ))
        .toList();
    final taxRate = _dishTaxType == 'ninguno'
        ? 0
        : ((double.tryParse(_dishTaxPctCtrl.text.replaceAll(',', '.')) ?? 0) *
                100)
            .round();
    final ok = await widget.onSaveDish(
      id: _dishId,
      name: _dishNameCtrl.text,
      description: _dishDescCtrl.text,
      category: _dishCategory,
      price: int.tryParse(_dishPriceCtrl.text.trim()) ?? 0,
      sku: _dishSkuCtrl.text,
      taxType: _dishTaxType,
      taxRate: taxRate,
      variantes: parsedVariants,
      image: _dishImage,
      available: _dishAvailable,
    );
    if (ok && mounted) setState(() => _editingDish = false);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.busy || _uploading;
    if (_editingDish || _showCategories) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: disabled
                  ? null
                  : () => setState(() {
                        _editingDish = false;
                        _showCategories = false;
                        _catId = null;
                        _catNameCtrl.clear();
                      }),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Volver a productos'),
            ),
          ),
          const SizedBox(height: 8),
          if (_editingDish) _buildDishEditor(disabled) else _buildCategories(),
        ],
      );
    }

    final restaurant = widget.restaurant;
    final categories = {
      for (final item in restaurant.categories) item.id: item.name
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RestaurantTaskCard(
          icon: Icons.category_outlined,
          title: categories.isEmpty ? 'Crear categoría' : 'Categorías',
          description: categories.isEmpty
              ? 'Organiza la carta antes de agregar el primer producto'
              : 'Renombra y ordena las categorías de la carta',
          onTap: disabled ? null : () => setState(() => _showCategories = true),
        ),
        const SizedBox(height: 16),
        TafuCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text('Productos', style: TafuTheme.serif(24)),
                  if (categories.isNotEmpty)
                    ElevatedButton.icon(
                      onPressed: disabled ? null : () => _openDishEditor(),
                      icon: const Icon(Icons.add),
                      label: const Text('Agregar producto'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (restaurant.dishes.isEmpty)
                const Text('Todavía no tienes productos.',
                    style: TextStyle(color: TafuColors.muted)),
              for (final dish in restaurant.dishes)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: disabled ? null : () => _openDishEditor(dish),
                  leading: TafuPhoto(
                      src: dish.image,
                      width: 48,
                      height: 48,
                      borderRadius: 9,
                      fit: BoxFit.cover),
                  title: Text(dish.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([
                    if (categories[dish.category] case final name?) name,
                    '${dish.variantes.isNotEmpty ? 'Desde ' : ''}${formatCop(dish.precioDesde)}',
                    dish.available ? 'Visible' : 'Oculto',
                  ].join(' · ')),
                  trailing: const Icon(Icons.chevron_right),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDishEditor(bool disabled) {
    return TafuCard(
      child: Form(
        key: _dishFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _dishId != null ? 'Editar producto' : 'Nuevo producto',
              style: TafuTheme.serif(20),
            ),
            const SizedBox(height: 12),
            PhotoInputWidget(
              image: _dishImage,
              type: 'producto',
              busy: _uploading,
              onBusyChanged: (b) => setState(() => _uploading = b),
              onChanged: (img) => setState(() => _dishImage = img),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _dishNameCtrl,
              maxLength: 75,
              decoration: const InputDecoration(
                labelText: 'Nombre del producto',
                counterText: '',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Escribe el nombre.' : null,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (_variants.isEmpty)
                  SizedBox(
                    width: 210,
                    child: TextFormField(
                      controller: _dishPriceCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Precio en COP'),
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '');
                        if (n == null || n < 1 || n > 10000000) {
                          return 'Precio entre 1 y 10.000.000';
                        }
                        return null;
                      },
                    ),
                  ),
                SizedBox(
                  width: 230,
                  child: DropdownButtonFormField<String>(
                    initialValue: widget.restaurant.categories
                            .any((c) => c.id == _dishCategory)
                        ? _dishCategory
                        : (widget.restaurant.categories.isNotEmpty
                            ? widget.restaurant.categories.first.id
                            : null),
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: widget.restaurant.categories
                        .map((c) =>
                            DropdownMenuItem(value: c.id, child: Text(c.name)))
                        .toList(),
                    onChanged: (v) => setState(() => _dishCategory = v ?? ''),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ExpansionTile(
              key: ValueKey(_dishId),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              maintainState: true,
              initiallyExpanded: _variants.isNotEmpty,
              title: const Text('Variantes, código e impuestos'),
              children: [
                TextFormField(
                  controller: _dishSkuCtrl,
                  maxLength: 32,
                  decoration: const InputDecoration(
                    labelText: 'SKU del producto',
                    hintText: 'Automático si lo dejas vacío',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 14),
                // Variants editor
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: TafuColors.line),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Variantes del producto',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < _variants.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 150,
                                child: TextFormField(
                                  controller: _variants[i].nombre,
                                  maxLength: 45,
                                  decoration: const InputDecoration(
                                    labelText: 'Nombre',
                                    hintText: 'Ej. Mediana',
                                    counterText: '',
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Requerido'
                                          : null,
                                ),
                              ),
                              SizedBox(
                                width: 130,
                                child: TextFormField(
                                  controller: _variants[i].precio,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: 'Precio COP'),
                                  validator: (v) {
                                    final n = int.tryParse(v?.trim() ?? '');
                                    return (n == null || n < 1)
                                        ? 'Inválido'
                                        : null;
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 120,
                                child: TextFormField(
                                  controller: _variants[i].sku,
                                  maxLength: 32,
                                  decoration: const InputDecoration(
                                    labelText: 'SKU',
                                    hintText: 'Automático',
                                    counterText: '',
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: disabled
                                    ? null
                                    : () => setState(() {
                                          _variants[i].dispose();
                                          _variants.removeAt(i);
                                        }),
                                icon: const Icon(Icons.close, size: 19),
                                tooltip: 'Quitar variante',
                              ),
                            ],
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: disabled || _variants.length >= 16
                            ? null
                            : () => setState(
                                () => _variants.add(_EditableVariant())),
                        icon: const Icon(Icons.add, size: 17),
                        label: const Text('Agregar variante'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        initialValue: _dishTaxType,
                        decoration: const InputDecoration(
                            labelText: 'Impuesto incluido'),
                        items: const [
                          DropdownMenuItem(
                              value: 'ninguno', child: Text('Sin desglose')),
                          DropdownMenuItem(value: 'IVA', child: Text('IVA')),
                          DropdownMenuItem(
                              value: 'INC', child: Text('Impuesto al consumo')),
                        ],
                        onChanged: (v) =>
                            setState(() => _dishTaxType = v ?? 'ninguno'),
                      ),
                    ),
                    if (_dishTaxType != 'ninguno')
                      SizedBox(
                        width: 160,
                        child: TextFormField(
                          controller: _dishTaxPctCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'Tarifa (%)'),
                          validator: (v) {
                            final d =
                                double.tryParse((v ?? '').replaceAll(',', '.'));
                            if (d == null || d < 0 || d > 100) return '0 a 100';
                            return null;
                          },
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
            TextFormField(
              controller: _dishDescCtrl,
              maxLength: 350,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'Descripción', counterText: ''),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _dishAvailable,
              onChanged: (v) => setState(() => _dishAvailable = v ?? true),
              title: const Text('Visible en la carta'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton(
                  onPressed: disabled ? null : _submitDish,
                  child: const Text('Guardar producto'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategories() {
    return TafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Categorías', style: TafuTheme.serif(24)),
          const SizedBox(height: 10),
          for (var i = 0; i < widget.restaurant.categories.length; i++)
            Builder(builder: (context) {
              final item = widget.restaurant.categories[i];
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: TafuColors.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() {
                          _catId = item.id;
                          _catNameCtrl.text = item.name;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            item.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 15),
                          ),
                        ),
                      ),
                    ),
                    if (widget.restaurant.categories.length > 1)
                      PopupMenuButton<String>(
                        enabled: !widget.busy,
                        tooltip: 'Ordenar ${item.name}',
                        onSelected: (direction) =>
                            widget.onMoveCategory(item.id, direction),
                        itemBuilder: (context) => [
                          if (i > 0)
                            const PopupMenuItem(
                                value: 'up', child: Text('Subir')),
                          if (i < widget.restaurant.categories.length - 1)
                            const PopupMenuItem(
                                value: 'down', child: Text('Bajar')),
                        ],
                      ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 14),
          TextField(
            controller: _catNameCtrl,
            maxLength: 45,
            decoration: InputDecoration(
              labelText:
                  _catId != null ? 'Editar categoría' : 'Nueva categoría',
              hintText: 'Ej. Pizzas clásicas',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton(
                onPressed: widget.busy
                    ? null
                    : () async {
                        if (_catNameCtrl.text.trim().isEmpty) return;
                        final ok = await widget.onSaveCategory(
                          id: _catId,
                          name: _catNameCtrl.text,
                        );
                        if (ok && mounted) {
                          setState(() {
                            _catId = null;
                            _catNameCtrl.clear();
                          });
                        }
                      },
                child: Text(
                    _catId != null ? 'Guardar categoría' : 'Agregar categoría'),
              ),
              if (_catId != null)
                OutlinedButton(
                  onPressed: () => setState(() {
                    _catId = null;
                    _catNameCtrl.clear();
                  }),
                  child: const Text('Cancelar'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
