import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/tafu_repository.dart';
import '../models/tafu_models.dart';
import '../widgets/customer_ui.dart';
import '../utils/formatters.dart';
import '../widgets/tafu_widgets.dart';

class CartLine {
  final Dish dish;
  final DishVariant variant;
  final String key;
  final int quantity;

  const CartLine({
    required this.dish,
    required this.variant,
    required this.key,
    required this.quantity,
  });
}

class CheckoutPage extends StatefulWidget {
  final RestaurantData restaurant;
  final List<CartLine> lines;
  final int total;
  final String initialTable;
  final bool fromQr;
  final void Function(String key, int quantity) onSetQuantity;
  final VoidCallback onClearCart;
  final Future<void> Function() onRefreshMenu;

  const CheckoutPage({
    super.key,
    required this.restaurant,
    required this.lines,
    required this.total,
    required this.initialTable,
    required this.fromQr,
    required this.onSetQuantity,
    required this.onClearCart,
    required this.onRefreshMenu,
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

enum _CheckoutStep { cart, details, confirmation, order }

class _CheckoutPageState extends State<CheckoutPage> {
  _CheckoutStep _step = _CheckoutStep.cart;
  List<CartLine> _submittedLines = const [];
  int _submittedTotal = 0;
  final _formKey = GlobalKey<FormState>();
  late String _mode;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _tableCtrl;
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _neighborhoodCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _busy = false;
  String _error = '';
  OrderRecord? _receipt;
  String? _lastFingerprint;
  String? _pendingRequestId;

  @override
  void initState() {
    super.initState();
    _mode = (widget.initialTable.isEmpty &&
            widget.restaurant.delivery &&
            !widget.fromQr)
        ? 'domicilio'
        : 'mesa';
    _nameCtrl = TextEditingController();
    _tableCtrl = TextEditingController(text: widget.initialTable);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _tableCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _neighborhoodCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || widget.lines.isEmpty) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = '';
    });

    final items = widget.lines
        .map((l) => {
              'id': l.dish.id,
              'variantId': l.variant.id,
              'price': l.variant.precio,
              'quantity': l.quantity,
            })
        .toList();
    final fingerprint = jsonEncode({
      'mode': _mode,
      'name': _nameCtrl.text,
      'table': _tableCtrl.text,
      'phone': _phoneCtrl.text,
      'address': _addressCtrl.text,
      'neighborhood': _neighborhoodCtrl.text,
      'notes': _notesCtrl.text,
      'items': items,
    });
    if (_lastFingerprint != fingerprint || _pendingRequestId == null) {
      _lastFingerprint = fingerprint;
      _pendingRequestId = generateRequestId();
    }

    final lines = List<CartLine>.of(widget.lines);
    final total = widget.total;
    try {
      final result = await TafuRepository.instance.submitClientOrder(
        restaurantSlug: widget.restaurant.slug,
        mode: _mode,
        name: _nameCtrl.text,
        table: _tableCtrl.text,
        phone: _phoneCtrl.text,
        address: _addressCtrl.text,
        neighborhood: _neighborhoodCtrl.text,
        notes: _notesCtrl.text,
        items: items,
        requestId: _pendingRequestId!,
      );
      if (!mounted) return;
      setState(() {
        _receipt = result;
        _submittedLines = lines;
        _submittedTotal = total;
        _step = _CheckoutStep.confirmation;
      });
      widget.onClearCart();
    } on TafuApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.status == 409) await widget.onRefreshMenu();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() {
    if (_busy) return;
    switch (_step) {
      case _CheckoutStep.details:
        setState(() => _step = _CheckoutStep.cart);
      case _CheckoutStep.confirmation:
      case _CheckoutStep.order:
      case _CheckoutStep.cart:
        Navigator.of(context).pop();
    }
  }

  Future<void> _openWhatsApp() async {
    final opened = await launchUrl(
      Uri.parse(_receipt!.whatsappUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      setState(() => _error = 'No se pudo abrir WhatsApp. Intenta de nuevo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      _CheckoutStep.cart => 'Mi pedido',
      _CheckoutStep.details => 'Datos del pedido',
      _CheckoutStep.confirmation => 'Confirmación',
      _CheckoutStep.order => 'Resumen del pedido',
    };
    final delivery = _mode == 'domicilio';

    return PopScope(
      canPop: !_busy && _step != _CheckoutStep.details,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy && _step == _CheckoutStep.details) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          centerTitle: true,
          leading: BackButton(onPressed: _busy ? () {} : _back),
        ),
        body: SafeArea(
          bottom: false,
          child: CustomerWidth(
            child: AnimatedSwitcher(
              duration: customerMotion(context, 240),
              layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
              child: switch (_step) {
                _CheckoutStep.cart => _cart(),
                _CheckoutStep.details => _details(delivery),
                _CheckoutStep.confirmation => _confirmation(),
                _CheckoutStep.order => _order(),
              },
            ),
          ),
        ),
        bottomNavigationBar: _footer(delivery),
      ),
    );
  }

  Widget? _footer(bool delivery) {
    switch (_step) {
      case _CheckoutStep.cart:
        if (widget.lines.isEmpty) return null;
        return CustomerFooter(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              _total(widget.total, delivery ? 'Subtotal' : 'Total'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => setState(() {
                  _error = '';
                  _step = _CheckoutStep.details;
                }),
                child: const Text('Continuar'),
              ),
            ]));
      case _CheckoutStep.details:
        return CustomerFooter(
            child: ElevatedButton.icon(
          onPressed: _busy || widget.lines.isEmpty ? null : _submit,
          icon: Icon(
              delivery ? Icons.chat_outlined : Icons.shopping_bag_outlined),
          label: Text(_busy
              ? 'Enviando…'
              : delivery
                  ? 'Preparar pedido a domicilio'
                  : 'Confirmar pedido'),
        ));
      case _CheckoutStep.confirmation:
        return CustomerFooter(
            child: ElevatedButton(
          onPressed: _receipt!.whatsappUrl.isNotEmpty
              ? _openWhatsApp
              : () => setState(() => _step = _CheckoutStep.order),
          child: Text(_receipt!.whatsappUrl.isNotEmpty
              ? 'Abrir WhatsApp'
              : 'Ver mi pedido'),
        ));
      case _CheckoutStep.order:
        return CustomerFooter(
            child: ElevatedButton(
                onPressed: _back, child: const Text('Volver a la carta')));
    }
  }

  Widget _cart() {
    if (widget.lines.isEmpty) {
      return Center(
        key: const ValueKey('carrito-vacio'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.shopping_bag_outlined,
              size: 44, color: customerAccent),
          const SizedBox(height: 14),
          const Text('Tu pedido está vacío.'),
          TextButton(onPressed: _back, child: const Text('Ver la carta')),
        ]),
      );
    }
    final itemCount = widget.lines.fold(0, (sum, line) => sum + line.quantity);
    return ListView(
      key: const ValueKey('carrito'),
      padding: const EdgeInsets.all(18),
      children: [
        Text(itemCount == 1 ? '1 producto' : '$itemCount productos',
            style: const TextStyle(color: customerMuted)),
        const SizedBox(height: 12),
        for (final line in widget.lines) _line(line, editable: true),
      ],
    );
  }

  Widget _line(CartLine line, {bool editable = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: CustomerPanel(
          padding: const EdgeInsets.all(11),
          child: Row(children: [
            TafuPhoto(
                src: line.dish.image,
                width: 56,
                height: 56,
                borderRadius: 12,
                fit: BoxFit.contain),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(productLabel(line.dish.name, line.variant.nombre),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                      '${editable ? '' : '${line.quantity} × '}${formatCop(line.variant.precio * (editable ? line.quantity : 1))}',
                      style: const TextStyle(
                          color: customerAccent, fontWeight: FontWeight.w700)),
                ])),
            if (editable) ...[
              const SizedBox(width: 6),
              TafuStepper(
                  value: line.quantity,
                  min: 0,
                  onChanged: (value) => widget.onSetQuantity(line.key, value)),
            ],
          ]),
        ),
      );

  Widget _total(int value, String label) => Row(
        children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15))),
          Text(formatCop(value), style: customerTitle(23)),
        ],
      );

  Widget _details(bool delivery) => ListView(
        key: const ValueKey('datos-pedido'),
        padding: const EdgeInsets.all(18),
        children: [
          if (_error.isNotEmpty)
            TafuNoticeBanner(message: _error, isError: true),
          if (widget.lines.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 14),
              child: Text(
                  'Los platos ya no están disponibles. Vuelve a la carta para elegir otros.'),
            ),
          Form(
            key: _formKey,
            child: CustomerPanel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('¿Cómo quieres tu pedido?', style: customerTitle(19)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      CustomerChoice(
                          label: 'En mesa',
                          selected: !delivery,
                          onPressed: () {
                            if (!_busy) {
                              setState(() {
                                _mode = 'mesa';
                                _error = '';
                              });
                            }
                          }),
                      if (widget.restaurant.delivery)
                        CustomerChoice(
                            label: 'Domicilio',
                            selected: delivery,
                            onPressed: () {
                              if (!_busy) {
                                setState(() {
                                  _mode = 'domicilio';
                                  _error = '';
                                });
                              }
                            }),
                    ]),
                    const SizedBox(height: 16),
                    if (!delivery)
                      _field(_tableCtrl, 'Mesa', 12,
                          validator: (value) => isValidTable(value ?? '')
                              ? null
                              : 'Escribe el número o nombre de la mesa.'),
                    _field(_nameCtrl, 'Nombre', 80,
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'Escribe tu nombre.'
                            : null),
                    if (delivery) ...[
                      _field(_phoneCtrl, 'Teléfono', 24,
                          keyboard: TextInputType.phone,
                          validator: (value) =>
                              isValidPhone(normalizePhone(value ?? ''))
                                  ? null
                                  : 'Escribe un teléfono válido.'),
                      _field(_addressCtrl, 'Dirección', 140,
                          validator: (value) => (value ?? '').trim().isEmpty
                              ? 'Escribe la dirección.'
                              : null),
                      _field(_neighborhoodCtrl, 'Barrio', 80,
                          validator: (value) => (value ?? '').trim().isEmpty
                              ? 'Escribe el barrio.'
                              : null),
                    ],
                    _field(_notesCtrl, 'Observaciones', 350, rows: 2),
                    if (delivery)
                      const Text(
                          'El restaurante confirma el envío y el plazo por WhatsApp.',
                          style: TextStyle(color: customerMuted)),
                  ]),
            ),
          ),
          const SizedBox(height: 12),
          CustomerPanel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Resumen', style: customerTitle(19)),
                const SizedBox(height: 12),
                _total(widget.total, delivery ? 'Subtotal' : 'Total'),
              ])),
        ],
      );

  Widget _field(
    TextEditingController controller,
    String label,
    int limit, {
    int rows = 1,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          enabled: !_busy,
          maxLength: limit,
          maxLines: rows,
          keyboardType: keyboard,
          validator: validator,
          decoration: InputDecoration(labelText: label, counterText: ''),
        ),
      );

  Widget _confirmation() {
    final receipt = _receipt!;
    final needsWhatsApp = receipt.whatsappUrl.isNotEmpty;
    return Center(
      key: const ValueKey('pedido-confirmacion'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            duration: customerMotion(context, 520),
            curve: Curves.easeOutBack,
            tween: Tween(begin: .65, end: 1),
            builder: (context, value, child) =>
                Transform.scale(scale: value, child: child),
            child: Icon(
                needsWhatsApp
                    ? Icons.chat_bubble_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: const Color(0xFF236747),
                size: 82),
          ),
          const SizedBox(height: 20),
          Text(needsWhatsApp ? 'Confirma por WhatsApp' : 'Pedido recibido',
              style: customerTitle(30), textAlign: TextAlign.center),
          const SizedBox(height: 7),
          Text('Pedido #${receipt.id}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
              needsWhatsApp
                  ? 'Envía el mensaje en el chat para que el restaurante confirme tu pedido.'
                  : 'Tu pedido llegó a ${widget.restaurant.name} para la mesa ${receipt.table}.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: customerMuted)),
          if (_error.isNotEmpty)
            TafuNoticeBanner(message: _error, isError: true),
          if (needsWhatsApp)
            TextButton(
                onPressed: () => setState(() => _step = _CheckoutStep.order),
                child: const Text('Ver mi pedido')),
        ]),
      ),
    );
  }

  Widget _order() {
    final receipt = _receipt!;
    final needsWhatsApp = receipt.whatsappUrl.isNotEmpty;
    return ListView(
      key: const ValueKey('pedido-resumen'),
      padding: const EdgeInsets.all(18),
      children: [
        Text('Pedido #${receipt.id}', style: customerTitle(24)),
        const SizedBox(height: 8),
        Text(
            needsWhatsApp
                ? 'Por confirmar en WhatsApp'
                : 'Recibido · Mesa ${receipt.table}',
            style: const TextStyle(color: customerMuted)),
        const SizedBox(height: 14),
        for (final line in _submittedLines) _line(line),
        CustomerPanel(
            child:
                _total(_submittedTotal, needsWhatsApp ? 'Subtotal' : 'Total')),
        if (needsWhatsApp)
          TextButton(
              onPressed: _openWhatsApp, child: const Text('Abrir WhatsApp')),
        if (_error.isNotEmpty) TafuNoticeBanner(message: _error, isError: true),
      ],
    );
  }
}
