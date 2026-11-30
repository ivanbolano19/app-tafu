import 'dart:async';
import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/tafu_repository.dart';
import '../models/tafu_models.dart';
import '../theme/tafu_theme.dart';
import '../utils/formatters.dart';
import '../utils/web_download.dart';
import '../widgets/receipt_view.dart';
import '../widgets/tafu_widgets.dart';
import '../widgets/restaurant_task_card.dart';
import 'billing_tab.dart';

String _differenceLabel(int value) => value == 0
    ? 'Caja cuadrada'
    : '${value < 0 ? 'Faltante ' : 'Sobrante '}${formatCop(value.abs())}';

class PosTab extends StatefulWidget {
  final RestaurantData restaurant;
  final List<OrderRecord> orders;
  final bool busy;
  final Future<void> Function() onRefreshParent;
  final Future<BillingConfig?> Function(BillingConfig config) onSaveBilling;
  final Future<T?> Function<T>(Future<T> Function() action, {String? successMsg}) onRunAction;

  const PosTab({
    super.key,
    required this.restaurant,
    required this.orders,
    required this.busy,
    required this.onRefreshParent,
    required this.onSaveBilling,
    required this.onRunAction,
  });

  @override
  State<PosTab> createState() => _PosTabState();
}

class _PosTabState extends State<PosTab> {
  String _tab = 'inicio';
  PosPanelData? _pos;
  String _error = '';
  String _selectedReceiptId = '';
  Timer? _timer;

  // Open shift form
  late final TextEditingController _cashierCtrl;
  final _openingCtrl = TextEditingController(text: '0');

  // Sale form state
  String _orderId = '';
  String _itemKey = '';
  final Map<String, int> _cart = {};
  String _payment = 'efectivo';
  final _receivedCtrl = TextEditingController();
  final _buyerNameCtrl = TextEditingController();
  String _buyerIdType = '';
  final _buyerIdCtrl = TextEditingController();
  final _buyerEmailCtrl = TextEditingController();
  String? _lastSaleSig;
  String? _pendingSaleReqId;

  // Electronic linkage state
  String _fiscalType = 'factura_electronica';
  final _fiscalNumberCtrl = TextEditingController();
  final _fiscalCodeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cashierCtrl = TextEditingController(text: widget.restaurant.billing.cashier);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!widget.busy) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cashierCtrl.dispose();
    _openingCtrl.dispose();
    _receivedCtrl.dispose();
    _buyerNameCtrl.dispose();
    _buyerIdCtrl.dispose();
    _buyerEmailCtrl.dispose();
    _fiscalNumberCtrl.dispose();
    _fiscalCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await TafuRepository.instance.loadPos();
      if (!mounted) return;
      setState(() {
        _pos = data;
        _error = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  void _openCloseShiftDialog(CashShift active) {
    final countedCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final counted = int.tryParse(countedCtrl.text.trim());
          final diff = counted != null ? counted - active.expected : null;
          return Dialog(
            backgroundColor: TafuColors.cream,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Cerrar turno de caja', style: TafuTheme.serif(24)),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Cuenta todo el efectivo del cajón, incluida la base. Al confirmar, tendrás que abrir un nuevo turno para seguir cobrando.',
                      style: TextStyle(color: TafuColors.muted),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Efectivo esperado'),
                        Text(
                          formatCop(active.expected),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: countedCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDlgState(() {}),
                      decoration: const InputDecoration(labelText: 'Efectivo contado'),
                    ),
                    if (diff != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: TafuColors.paper,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: TafuColors.line),
                        ),
                        child: Text(
                          _differenceLabel(diff),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: widget.busy || counted == null || counted < 0
                          ? null
                          : () async {
                              final ok = await widget.onRunAction<bool>(() async {
                                await TafuRepository.instance.closeCashShift(
                                  shiftId: active.id,
                                  counted: counted,
                                );
                                await _load();
                                await widget.onRefreshParent();
                                return true;
                              }, successMsg: 'Turno cerrado.');
                              if (ok == true && ctx.mounted) Navigator.of(ctx).pop();
                            },
                      icon: const Icon(Icons.lock_outline, size: 17),
                      label: const Text('Confirmar cierre'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pos = _pos;
    final closed = (pos?.shifts.where((s) => s.closedAt != null).toList() ?? [])
      ..sort((a, b) => (b.closedAt ?? '').compareTo(a.closedAt ?? ''));
    final selectedReceipt =
        pos?.receipts.where((r) => r.id == _selectedReceiptId).firstOrNull;
    final isWide = MediaQuery.sizeOf(context).width >= 940;

    if (_tab == 'inicio') {
      return Column(
        spacing: 12,
        children: [
          RestaurantTaskCard(
            icon: Icons.payments_outlined,
            title: 'Caja y ventas',
            description: pos?.active == null
                ? 'Abre caja o consulta el último turno'
                : 'Caja abierta · Registra una venta',
            onTap: () => setState(() => _tab = 'caja'),
          ),
          RestaurantTaskCard(
            icon: Icons.description_outlined,
            title: 'Comprobantes',
            description:
                'Consulta ventas y vuelve a descargar sus comprobantes',
            onTap: () => setState(() => _tab = 'recibos'),
          ),
          RestaurantTaskCard(
            icon: Icons.tune,
            title: 'Facturación',
            description:
                'Configura el emisor y la plantilla de los comprobantes',
            onTap: () => setState(() => _tab = 'plantilla'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed:
                widget.busy ? null : () => setState(() => _tab = 'inicio'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Volver a punto de venta'),
          ),
        ),
        const SizedBox(height: 12),
        if (_error.isNotEmpty)
          Row(
            children: [
              Expanded(child: TafuNoticeBanner(message: _error, isError: true)),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
            ],
          ),
        if (pos == null && _error.isEmpty && _tab != 'plantilla')
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('Abriendo el POS…'),
          ),
        if (pos != null && _tab == 'caja') ...[
          if (!widget.restaurant.billing.isIssuerComplete) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TafuColors.paper,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TafuColors.line),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  const Text(
                    'Completa los datos del emisor antes de cobrar las ventas que vas a facturar.',
                  ),
                  OutlinedButton(
                    onPressed: () => setState(() => _tab = 'plantilla'),
                    child: const Text('Configurar facturación'),
                  ),
                ],
              ),
            ),
          ],
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    flex: 2,
                    child: _buildCashCard(pos.active, closed.firstOrNull)),
                const SizedBox(width: 20),
                Expanded(flex: 3, child: _buildSaleCard(pos.active)),
              ],
            )
          else ...[
            _buildCashCard(pos.active, closed.firstOrNull),
            const SizedBox(height: 18),
            _buildSaleCard(pos.active),
          ],
          if (closed.isNotEmpty) ...[
            const SizedBox(height: 20),
            TafuCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Historial de cierres', style: TafuTheme.serif(22)),
                  const SizedBox(height: 10),
                  for (final shift in closed)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: const BoxDecoration(
                        border:
                            Border(bottom: BorderSide(color: TafuColors.line)),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(shift.cashier,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              Text(
                                'Cerró ${formatColombiaDateTime(shift.closedAt ?? '')}',
                                style: const TextStyle(
                                    color: TafuColors.muted, fontSize: 12.5),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Esperado / contado',
                                  style: TextStyle(
                                      color: TafuColors.muted, fontSize: 12)),
                              Text(
                                  '${formatCop(shift.expected)} / ${formatCop(shift.counted ?? 0)}'),
                            ],
                          ),
                          Text(
                            _differenceLabel(shift.difference ?? 0),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
        if (pos != null && _tab == 'recibos')
          isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: _buildReceiptsList(pos)),
                    const SizedBox(width: 20),
                    if (selectedReceipt != null)
                      Expanded(
                        flex: 3,
                        child: _buildReceiptDetail(
                            selectedReceipt, pos.bridgeReady),
                      ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildReceiptsList(pos),
                    if (selectedReceipt != null) ...[
                      const SizedBox(height: 18),
                      _buildReceiptDetail(selectedReceipt, pos.bridgeReady),
                    ],
                  ],
                ),
        if (_tab == 'plantilla')
          BillingTab(
            restaurant: widget.restaurant,
            busy: widget.busy,
            onSaveBilling: widget.onSaveBilling,
          ),
      ],
    );
  }

  Widget _buildCashCard(CashShift? active, CashShift? latest) {
    return TafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Turno de caja', style: TafuTheme.serif(22)),
                    if (active != null)
                      Text(
                        '${active.cashier} · Abrió ${formatColombiaDateTime(active.openedAt)}',
                        style: const TextStyle(color: TafuColors.muted, fontSize: 13),
                      ),
                  ],
                ),
              ),
              TafuStatusBadge(
                label: active != null ? 'Caja abierta' : 'Caja cerrada',
                positive: active != null,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (active != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TafuColors.savedBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Efectivo esperado en el cajón',
                      style: TextStyle(color: TafuColors.savedFg)),
                  const SizedBox(height: 4),
                  Text(
                    formatCop(active.expected),
                    style: TafuTheme.serif(26, color: TafuColors.greenDark),
                  ),
                  const Text(
                    'Base de apertura + ventas en efectivo',
                    style: TextStyle(fontSize: 12, color: TafuColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _summaryRow('Base de apertura', formatCop(active.opening)),
            for (final entry in active.payments.entries)
              _summaryRow(
                'Ventas · ${paymentLabels[entry.key] ?? entry.key}',
                formatCop(entry.value),
              ),
            const Divider(height: 18),
            _summaryRow(
              'Ventas del turno (${active.sales})',
              formatCop(active.gross),
              bold: true,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: widget.busy ? null : () => _openCloseShiftDialog(active),
              icon: const Icon(Icons.lock_outline, size: 17),
              label: const Text('Cerrar turno'),
            ),
          ] else ...[
            const Text(
              'Abre un turno para cobrar ventas de mostrador y pedidos confirmados.',
              style: TextStyle(color: TafuColors.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cashierCtrl,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Responsable del turno',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _openingCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Base de apertura en efectivo',
                helperText: 'Dinero que hay en el cajón al empezar. Escribe 0 si está vacío.',
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: widget.busy
                  ? null
                  : () async {
                      final opening = int.tryParse(_openingCtrl.text.trim()) ?? -1;
                      await widget.onRunAction(() async {
                        await TafuRepository.instance.openCashShift(
                          cashier: _cashierCtrl.text,
                          opening: opening,
                        );
                        await _load();
                      }, successMsg: 'Caja abierta.');
                    },
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: const Text('Abrir caja'),
            ),
            if (latest != null) ...[
              const SizedBox(height: 12),
              Text(
                'Último cierre · ${formatColombiaDateTime(latest.closedAt ?? '')} · ${_differenceLabel(latest.difference ?? 0)}',
                style: const TextStyle(color: TafuColors.muted, fontSize: 13),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSaleCard(CashShift? active) {
    final eligible = widget.orders
        .where((o) => o.receiptNumber.isEmpty && o.status != 'pendiente' && o.status != 'cancelado')
        .toList();
    final selectedOrder = eligible.where((o) => o.id == _orderId).firstOrNull;
    final options = <({String key, String id, String variantId, String label, String sku, int price})>[];
    for (final dish in widget.restaurant.dishes.where((d) => d.available)) {
      for (final v in dish.opciones) {
        options.add((
          key: productKey(dish.id, v.id),
          id: dish.id,
          variantId: v.id,
          label: productLabel(dish.name, v.nombre),
          sku: v.sku,
          price: v.precio,
        ));
      }
    }
    final cartItems = options.where((o) => (_cart[o.key] ?? 0) > 0).toList();
    final amount = selectedOrder?.total ??
        (_orderId.isNotEmpty
            ? 0
            : cartItems.fold<int>(0, (s, o) => s + o.price * (_cart[o.key] ?? 0)));
    final cashReceived =
        _payment == 'efectivo' && _receivedCtrl.text.trim().isNotEmpty
            ? int.tryParse(_receivedCtrl.text.trim())
            : null;
    final isShort = cashReceived != null && cashReceived < amount;

    return TafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Registrar venta', style: TafuTheme.serif(22)),
          const SizedBox(height: 12),
          if (active == null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TafuColors.cream,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TafuColors.line),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_outline, size: 18, color: TafuColors.muted),
                  SizedBox(width: 8),
                  Expanded(child: Text('La venta se habilita al abrir la caja.')),
                ],
              ),
            )
          else ...[
            DropdownButtonFormField<String>(
              initialValue: _orderId.isEmpty || selectedOrder != null ? _orderId : '',
              decoration: const InputDecoration(labelText: 'Origen de la venta'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Venta de mostrador')),
                for (final o in eligible)
                  DropdownMenuItem(
                    value: o.id,
                    child: Text(
                      'Pedido #${o.id} · ${o.name.isNotEmpty ? o.name : (o.table.isNotEmpty ? 'Mesa ${o.table}' : o.mode)} · ${formatCop(o.total)}',
                    ),
                  ),
              ],
              onChanged: (v) => setState(() {
                _orderId = v ?? '';
                _buyerIdType = '';
                final found = eligible.where((o) => o.id == _orderId).firstOrNull;
                _buyerNameCtrl.text = found?.name ?? '';
              }),
            ),
            const SizedBox(height: 14),
            if (_orderId.isEmpty) ...[
              if (options.isEmpty)
                const Text(
                  'Agrega un producto visible en Catálogo para vender en mostrador.',
                  style: TextStyle(color: TafuColors.muted),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: options.any((o) => o.key == _itemKey) ? _itemKey : '',
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Producto o variante'),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('Selecciona un producto')),
                          for (final opt in options)
                            DropdownMenuItem(
                              value: opt.key,
                              child: Text(
                                '${opt.label} · ${opt.sku} · ${formatCop(opt.price)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _itemKey = v ?? ''),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: _itemKey.isEmpty || (_cart[_itemKey] ?? 0) >= 20
                          ? null
                          : () => setState(() => _cart[_itemKey] = (_cart[_itemKey] ?? 0) + 1),
                      icon: const Icon(Icons.add, size: 17),
                      label: const Text('Agregar'),
                    ),
                  ],
                ),
              if (cartItems.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final item in cartItems)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.label,
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(
                                formatCop(item.price * (_cart[item.key] ?? 0)),
                                style: const TextStyle(color: TafuColors.muted, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        TafuStepper(
                          value: _cart[item.key] ?? 0,
                          min: 0,
                          onChanged: (qty) => setState(() {
                            if (qty <= 0) {
                              _cart.remove(item.key);
                            } else {
                              _cart[item.key] = qty;
                            }
                          }),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 14),
            ],
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 210,
                  child: DropdownButtonFormField<String>(
                    initialValue: _payment,
                    decoration: const InputDecoration(labelText: 'Medio de pago'),
                    items: paymentLabels.entries
                        .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) => setState(() => _payment = v ?? 'efectivo'),
                  ),
                ),
                if (_payment == 'efectivo')
                  SizedBox(
                    width: 230,
                    child: TextField(
                      controller: _receivedCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Efectivo recibido',
                        helperText: 'Vacío si paga el valor exacto.',
                      ),
                    ),
                  ),
              ],
            ),
            if (amount > 0 && cashReceived != null) ...[
              const SizedBox(height: 8),
              TafuNoticeBanner(
                message: isShort
                    ? 'Falta ${formatCop(amount - cashReceived)}'
                    : 'Cambio ${formatCop(cashReceived - amount)}',
                isError: isShort,
              ),
            ],
            const SizedBox(height: 10),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Datos del comprador (Opcional)'),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _buyerNameCtrl,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Nombre o razón social',
                          counterText: '',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        initialValue: _buyerIdType,
                        decoration: const InputDecoration(labelText: 'Tipo de documento'),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('Sin identificar')),
                          for (final e in buyerIdLabels.entries)
                            DropdownMenuItem(value: e.key, child: Text(e.value)),
                        ],
                        onChanged: (v) => setState(() => _buyerIdType = v ?? ''),
                      ),
                    ),
                    if (_buyerIdType.isNotEmpty)
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: _buyerIdCtrl,
                          maxLength: 24,
                          decoration: const InputDecoration(
                            labelText: 'Número de documento',
                            counterText: '',
                          ),
                        ),
                      ),
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _buyerEmailCtrl,
                        maxLength: 160,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Correo del comprador',
                          counterText: '',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
            const Divider(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total a cobrar',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text(formatCop(amount), style: TafuTheme.serif(22, color: TafuColors.accent)),
              ],
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: widget.busy || amount <= 0 || isShort
                  ? null
                  : () async {
                      final saleItems = _orderId.isNotEmpty
                          ? <Map<String, dynamic>>[]
                          : cartItems
                              .map((i) => {
                                    'id': i.id,
                                    'variantId': i.variantId,
                                    'price': i.price,
                                    'quantity': _cart[i.key] ?? 0,
                                  })
                              .toList();
                      final sig = jsonEncode({
                        'shiftId': active.id,
                        'orderId': _orderId,
                        'payment': _payment,
                        'items': saleItems,
                        'cashReceived': cashReceived,
                        'buyerName': _buyerNameCtrl.text,
                        'buyerIdType': _buyerIdType,
                        'buyerId': _buyerIdCtrl.text,
                        'buyerEmail': _buyerEmailCtrl.text,
                      });
                      if (_lastSaleSig != sig || _pendingSaleReqId == null) {
                        _lastSaleSig = sig;
                        _pendingSaleReqId = generateRequestId();
                      }
                      final receipt = await widget.onRunAction<ReceiptRecord>(() async {
                        final res = await TafuRepository.instance.recordPosSale(
                          shiftId: active.id,
                          orderId: _orderId,
                          payment: _payment,
                          items: saleItems,
                          cashReceived: cashReceived,
                          buyerName: _buyerNameCtrl.text,
                          buyerIdType: _buyerIdType,
                          buyerId: _buyerIdCtrl.text,
                          buyerEmail: _buyerEmailCtrl.text,
                          requestId: _pendingSaleReqId!,
                        );
                        await _load();
                        await widget.onRefreshParent();
                        return res;
                      }, successMsg: 'Venta registrada.');
                      if (receipt != null && mounted) {
                        setState(() {
                          _cart.clear();
                          _orderId = '';
                          _receivedCtrl.clear();
                          _buyerNameCtrl.clear();
                          _buyerIdType = '';
                          _buyerIdCtrl.clear();
                          _buyerEmailCtrl.clear();
                          _lastSaleSig = null;
                          _pendingSaleReqId = null;
                          _selectedReceiptId = receipt.id;
                          _tab = 'recibos';
                        });
                      }
                    },
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: const Text('Cobrar y generar comprobante'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReceiptsList(PosPanelData pos) {
    return TafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Comprobantes de venta', style: TafuTheme.serif(22)),
          const SizedBox(height: 12),
          if (pos.receipts.isEmpty)
            const Text(
              'Las ventas de caja aparecerán aquí.',
              style: TextStyle(color: TafuColors.muted),
            )
          else
            for (final item in pos.receipts)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: TafuColors.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.number,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            '${formatColombiaDateTime(item.issuedAt)} · ${formatCop(item.total)}',
                            style: const TextStyle(color: TafuColors.muted, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _selectedReceiptId = item.id;
                        _fiscalType = item.fiscal?.type ?? 'factura_electronica';
                      }),
                      child: Text('Ver ${item.number}'),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildReceiptDetail(ReceiptRecord receipt, bool bridgeReady) {
    final fiscal = receipt.fiscal;
    return TafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReceiptView(receipt: receipt),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: triggerWebPrint,
            icon: const Icon(Icons.print_outlined, size: 18),
            label: const Text('Imprimir comprobante interno'),
          ),
          const Divider(height: 28),
          if (fiscal != null && fiscal.number.isNotEmpty) ...[
            Text('Documento electrónico', style: TafuTheme.serif(20)),
            const SizedBox(height: 6),
            Text('${fiscalLabels[fiscal.type] ?? fiscal.type} · ${fiscal.number}'),
            Text(
              fiscalStatusLabels[fiscal.status] ?? fiscal.status,
              style: const TextStyle(color: TafuColors.muted),
            ),
            if (fiscal.representationUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(fiscal.representationUrl),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new, size: 17),
                label: const Text('Abrir documento oficial'),
              ),
            ],
          ] else ...[
            Text('Facturar esta venta', style: TafuTheme.serif(20)),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _fiscalType,
              decoration: const InputDecoration(labelText: 'Tipo de documento'),
              items: fiscalLabels.entries
                  .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                  .toList(),
              onChanged: (v) => setState(() => _fiscalType = v ?? 'factura_electronica'),
            ),
            const SizedBox(height: 10),
            if (!bridgeReady)
              const Text(
                'Conecta un proveedor habilitado para emitir desde Tafu o vincula un documento emitido externamente.',
                style: TextStyle(color: TafuColors.muted, fontSize: 13.5),
              ),
            const SizedBox(height: 8),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Vincular documento ya emitido'),
              children: [
                TextField(
                  controller: _fiscalNumberCtrl,
                  maxLength: 45,
                  decoration: const InputDecoration(
                    labelText: 'Número oficial',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _fiscalCodeCtrl,
                  maxLength: 96,
                  decoration: InputDecoration(
                    labelText: _fiscalType == 'pos_electronico' ? 'CUDE (96 hex)' : 'CUFE (96 hex)',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: widget.busy
                        ? null
                        : () async {
                            final res = await widget.onRunAction<ReceiptRecord>(() async {
                              final updated =
                                  await TafuRepository.instance.registerFiscalDocument(
                                receiptId: receipt.id,
                                type: _fiscalType,
                                action: 'registrar',
                                number: _fiscalNumberCtrl.text,
                                code: _fiscalCodeCtrl.text,
                              );
                              await _load();
                              await widget.onRefreshParent();
                              return updated;
                            }, successMsg: 'Documento fiscal vinculado.');
                            if (res != null && mounted) {
                              _fiscalNumberCtrl.clear();
                              _fiscalCodeCtrl.clear();
                            }
                          },
                    child: const Text('Vincular documento'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}
