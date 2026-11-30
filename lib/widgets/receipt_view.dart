// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/tafu_models.dart';
import '../theme/tafu_theme.dart';
import '../utils/formatters.dart';
import 'tafu_widgets.dart';

class ReceiptView extends StatelessWidget {
  final ReceiptRecord receipt;
  final bool preview;

  const ReceiptView({super.key, required this.receipt, this.preview = false});

  @override
  Widget build(BuildContext context) {
    final issuer = receipt.issuer;
    final paper58 = issuer['paper'] == '58';
    final taxTotal = receipt.taxes.fold<int>(0, (s, t) => s + t.value);
    final units = receipt.items.fold<int>(0, (s, i) => s + i.quantity);
    final address = [
      (issuer['address'] ?? '').toString(),
      (issuer['city'] ?? '').toString(),
    ].where((s) => s.isNotEmpty).join(' · ');
    final tradeName = (issuer['tradeName'] ?? '').toString();
    final legalName = (issuer['legalName'] ?? '').toString();
    final showSku = issuer['showSku'] != false;

    return Center(
      child: Container(
        width: paper58 ? 250 : 330,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: TafuColors.line),
          boxShadow: const [
            BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 12,
            color: Colors.black87,
            height: 1.4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Column(
                children: [
                  if (receipt.logo.isNotEmpty) ...[
                    TafuPhoto(src: receipt.logo, width: 64, height: 64, borderRadius: 8),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    tradeName.isNotEmpty
                        ? tradeName
                        : (legalName.isNotEmpty ? legalName : 'Nombre del negocio'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  if (legalName.isNotEmpty && legalName != tradeName)
                    Text(legalName, textAlign: TextAlign.center),
                  if ((issuer['taxId'] ?? '').toString().isNotEmpty)
                    Text('NIT ${issuer['taxId']}', textAlign: TextAlign.center),
                  if ((issuer['branch'] ?? '').toString().isNotEmpty)
                    Text('Sede ${issuer['branch']}', textAlign: TextAlign.center),
                  if (address.isNotEmpty) Text(address, textAlign: TextAlign.center),
                  if ((issuer['phone'] ?? '').toString().isNotEmpty)
                    Text('Tel. ${issuer['phone']}', textAlign: TextAlign.center),
                  if ((issuer['email'] ?? '').toString().isNotEmpty)
                    Text(issuer['email'].toString(), textAlign: TextAlign.center),
                  if ((issuer['responsibilities'] ?? '').toString().isNotEmpty)
                    Text(issuer['responsibilities'].toString(), textAlign: TextAlign.center),
                ],
              ),
              const _DashedRule(),
              Center(
                child: Column(
                  children: [
                    const Text(
                      'Comprobante de venta',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text('Consecutivo interno ${receipt.number}'),
                    if (preview) const Text('Muestra de impresión'),
                  ],
                ),
              ),
              const _DashedRule(),
              if (receipt.issuedAt.isNotEmpty)
                _pair('Fecha y hora', formatColombiaDateTime(receipt.issuedAt)),
              if (receipt.cashier.isNotEmpty) _pair('Cajero', receipt.cashier),
              if (receipt.orderId.isNotEmpty) _pair('Pedido', '#${receipt.orderId}'),
              if (receipt.channel.isNotEmpty)
                _pair(
                  'Canal',
                  '${channelLabels[receipt.channel] ?? receipt.channel}${receipt.table.isNotEmpty ? ' ${receipt.table}' : ''}',
                ),
              if ((receipt.buyer['name'] ?? '').toString().isNotEmpty)
                _pair('Comprador', receipt.buyer['name'].toString()),
              if ((receipt.buyer['id'] ?? '').toString().isNotEmpty)
                _pair(
                  (receipt.buyer['idType'] ?? 'Documento').toString(),
                  receipt.buyer['id'].toString(),
                ),
              const _DashedRule(),
              // Items
              for (final item in receipt.items) ...[
                Text(
                  productLabel(item.name, item.variantName),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (showSku || (item.taxType.isNotEmpty && item.taxType != 'ninguno'))
                  Text(
                    [
                      if (showSku && (item.sku.isNotEmpty || item.productSku.isNotEmpty))
                        'SKU ${item.sku.isNotEmpty ? item.sku : item.productSku}',
                      if (item.taxType.isNotEmpty && item.taxType != 'ninguno')
                        '${item.taxType} ${item.taxRate / 100}%',
                    ].join(' · '),
                    style: const TextStyle(fontSize: 10.5, color: Colors.black54),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${item.quantity} ud. × ${formatTicketMoney(item.price)}'),
                    Text(formatTicketMoney(item.price * item.quantity)),
                  ],
                ),
                const SizedBox(height: 4),
              ],
              Text('Unidades vendidas $units'),
              const _DashedRule(),
              _pair('Subtotal sin impuestos', formatTicketMoney(receipt.base)),
              for (final tax in receipt.taxes)
                _pair(
                  '${tax.type} ${tax.rate / 100}% (Base ${formatTicketMoney(tax.base)})',
                  formatTicketMoney(tax.value),
                ),
              _pair('Total impuestos', formatTicketMoney(taxTotal)),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total COP',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  Text(
                    formatTicketMoney(receipt.total),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ],
              ),
              if (receipt.payment.isNotEmpty) ...[
                const _DashedRule(),
                _pair('Medio de pago', paymentLabels[receipt.payment] ?? receipt.payment),
                if (receipt.cashReceived != null) ...[
                  _pair('Efectivo recibido', formatTicketMoney(receipt.cashReceived!)),
                  _pair('Cambio', formatTicketMoney(receipt.change ?? 0)),
                ],
              ],
              if (receipt.fiscal != null) ...[
                const _DashedRule(),
                const Text(
                  'Documento electrónico asociado',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(fiscalLabels[receipt.fiscal!.type] ?? receipt.fiscal!.type),
                Text(fiscalStatusLabels[receipt.fiscal!.status] ?? receipt.fiscal!.status),
                if (receipt.fiscal!.number.isNotEmpty)
                  Text('Número fiscal ${receipt.fiscal!.number}'),
                if (receipt.fiscal!.code.isNotEmpty)
                  SelectableText(
                    '${receipt.fiscal!.type == 'pos_electronico' ? 'CUDE' : 'CUFE'} ${receipt.fiscal!.code}',
                    style: const TextStyle(fontSize: 10),
                  ),
              ],
              const _DashedRule(),
              if ((issuer['footer'] ?? '').toString().isNotEmpty)
                Text(issuer['footer'].toString(), textAlign: TextAlign.center),
              const Text(
                'Comprobante interno · Sin validez fiscal',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pair(String left, String right) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(left)),
          const SizedBox(width: 8),
          Text(right, textAlign: TextAlign.right),
        ],
      ),
    );
  }
}

class _DashedRule extends StatelessWidget {
  const _DashedRule();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Divider(color: Colors.black26, height: 1),
    );
  }
}
