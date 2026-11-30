// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/tafu_models.dart';
import '../theme/tafu_theme.dart';
import '../widgets/receipt_view.dart';
import '../widgets/tafu_widgets.dart';

class BillingTab extends StatefulWidget {
  final RestaurantData restaurant;
  final bool busy;
  final Future<BillingConfig?> Function(BillingConfig config) onSaveBilling;

  const BillingTab({
    super.key,
    required this.restaurant,
    required this.busy,
    required this.onSaveBilling,
  });

  @override
  State<BillingTab> createState() => _BillingTabState();
}

class _BillingTabState extends State<BillingTab> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _legalNameCtrl;
  late final TextEditingController _taxIdCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _branchCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _respCtrl;
  late final TextEditingController _cashierCtrl;
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _startCtrl;
  late final TextEditingController _footerCtrl;
  late String _paper;
  late bool _showLogo;
  late bool _showSku;

  @override
  void initState() {
    super.initState();
    final b = widget.restaurant.billing;
    _legalNameCtrl = TextEditingController(text: b.legalName);
    _taxIdCtrl = TextEditingController(text: b.taxId);
    _addressCtrl = TextEditingController(text: b.address);
    _cityCtrl = TextEditingController(text: b.city);
    _branchCtrl = TextEditingController(text: b.branch);
    _phoneCtrl = TextEditingController(text: b.phone);
    _emailCtrl = TextEditingController(text: b.email);
    _respCtrl = TextEditingController(text: b.responsibilities);
    _cashierCtrl = TextEditingController(text: b.cashier);
    _prefixCtrl = TextEditingController(text: b.prefix);
    _startCtrl = TextEditingController(text: '${b.start}');
    _footerCtrl = TextEditingController(text: b.footer);
    _paper = b.paper;
    _showLogo = b.showLogo;
    _showSku = b.showSku;
  }

  @override
  void dispose() {
    _legalNameCtrl.dispose();
    _taxIdCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _branchCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _respCtrl.dispose();
    _cashierCtrl.dispose();
    _prefixCtrl.dispose();
    _startCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  BillingConfig _currentDraft() => BillingConfig(
        legalName: _legalNameCtrl.text,
        taxId: _taxIdCtrl.text,
        address: _addressCtrl.text,
        city: _cityCtrl.text,
        branch: _branchCtrl.text,
        phone: _phoneCtrl.text,
        email: _emailCtrl.text,
        responsibilities: _respCtrl.text,
        cashier: _cashierCtrl.text,
        prefix: _prefixCtrl.text.isEmpty ? 'POS' : _prefixCtrl.text.toUpperCase(),
        start: int.tryParse(_startCtrl.text.trim()) ?? 1,
        footer: _footerCtrl.text,
        paper: _paper,
        showLogo: _showLogo,
        showSku: _showSku,
      );

  @override
  Widget build(BuildContext context) {
    final draft = _currentDraft();
    final isWide = MediaQuery.sizeOf(context).width >= 960;
    final previewReceipt = ReceiptRecord(
      id: 'preview',
      number: '${draft.prefix}-${draft.start.toString().padLeft(6, '0')}',
      payment: 'efectivo',
      cashier: draft.cashier.isNotEmpty ? draft.cashier : 'Cajero de ejemplo',
      issuedAt: '2026-11-20T18:30:00-05:00',
      orderId: 'MUESTRA',
      channel: 'mesa',
      table: '4',
      logo: draft.showLogo ? widget.restaurant.image : '',
      issuer: {...draft.toJson(), 'tradeName': widget.restaurant.name},
      buyer: const {'name': 'Consumidor final'},
      items: const [
        OrderLineItem(
          id: 'ej1',
          name: 'Plato de ejemplo',
          sku: 'EJ-01',
          quantity: 1,
          price: 27000,
          taxType: 'INC',
          taxRate: 800,
        ),
        OrderLineItem(
          id: 'ej2',
          name: 'Bebida de ejemplo',
          sku: 'EJ-02',
          quantity: 2,
          price: 4000,
        ),
      ],
      base: 33000,
      taxes: const [TaxSummaryLine(type: 'INC', rate: 800, base: 25000, value: 2000)],
      total: 35000,
      cashReceived: 50000,
      change: 15000,
    );

    final formCard = TafuCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Facturación y caja', style: TafuTheme.serif(24)),
            const SizedBox(height: 6),
            const Text(
              'Los datos guardados quedan en las ventas nuevas. Usa los datos de tu RUT para el emisor.',
              style: TextStyle(color: TafuColors.muted),
            ),
            if (!draft.isIssuerComplete) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TafuColors.cream,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: TafuColors.line),
                ),
                child: const Text(
                  'Para solicitar emisión, completa razón social, NIT, dirección fiscal y ciudad antes de cobrar.',
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Datos del emisor', style: TafuTheme.serif(18)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _field(_legalNameCtrl, 'Razón social o nombre en el RUT', 100),
                _field(_taxIdCtrl, 'NIT con dígito de verificación', 24),
                _field(_addressCtrl, 'Dirección fiscal', 120),
                _field(_cityCtrl, 'Ciudad o municipio', 90),
                _field(_branchCtrl, 'Sede', 80),
                _field(_phoneCtrl, 'Teléfono', 24, keyboard: TextInputType.phone),
                _field(_emailCtrl, 'Correo de facturación', 160,
                    keyboard: TextInputType.emailAddress),
              ],
            ),
            if ((widget.restaurant.location.isNotEmpty && _addressCtrl.text.isEmpty) ||
                (widget.restaurant.city.isNotEmpty && _cityCtrl.text.isEmpty)) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: () => setState(() {
                    if (_addressCtrl.text.isEmpty) {
                      _addressCtrl.text = widget.restaurant.location;
                    }
                    if (_cityCtrl.text.isEmpty) {
                      _cityCtrl.text = widget.restaurant.city;
                    }
                  }),
                  child: const Text('Completar dirección desde la carta'),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _respCtrl,
              maxLength: 160,
              maxLines: 2,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Responsabilidades tributarias que aplican',
                counterText: '',
              ),
            ),
            const SizedBox(height: 18),
            Text('Turno y tirilla interna', style: TafuTheme.serif(18)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _field(_cashierCtrl, 'Cajero habitual', 60),
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<String>(
                    initialValue: _paper,
                    decoration: const InputDecoration(labelText: 'Ancho de papel'),
                    items: const [
                      DropdownMenuItem(value: '80', child: Text('80 mm')),
                      DropdownMenuItem(value: '58', child: Text('58 mm')),
                    ],
                    onChanged: (v) => setState(() => _paper = v ?? '80'),
                  ),
                ),
                _field(_prefixCtrl, 'Prefijo interno', 10),
                _field(_startCtrl, 'Inicio de numeración interna', 9,
                    keyboard: TextInputType.number),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _footerCtrl,
              maxLength: 140,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Mensaje al pie', counterText: ''),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _showLogo,
              onChanged: (v) => setState(() => _showLogo = v ?? false),
              title: const Text('Imprimir la imagen del perfil cuando esté disponible'),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _showSku,
              onChanged: (v) => setState(() => _showSku = v ?? true),
              title: const Text('Mostrar SKU en el comprobante'),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: ElevatedButton.icon(
                onPressed: widget.busy
                    ? null
                    : () async {
                        final saved = await widget.onSaveBilling(_currentDraft());
                        if (saved != null && mounted) {
                          setState(() {
                            _prefixCtrl.text = saved.prefix;
                            _startCtrl.text = '${saved.start}';
                          });
                        }
                      },
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Guardar facturación y caja'),
              ),
            ),
          ],
        ),
      ),
    );

    final previewCard = TafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Vista previa · $_paper mm', style: TafuTheme.serif(22)),
          const SizedBox(height: 14),
          ReceiptView(receipt: previewReceipt, preview: true),
        ],
      ),
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: formCard),
          const SizedBox(width: 20),
          Expanded(flex: 2, child: previewCard),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        formCard,
        const SizedBox(height: 18),
        previewCard,
      ],
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label,
    int maxLen, {
    TextInputType? keyboard,
  }) {
    return SizedBox(
      width: 240,
      child: TextFormField(
        controller: ctrl,
        maxLength: maxLen,
        keyboardType: keyboard,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: label, counterText: ''),
      ),
    );
  }
}
