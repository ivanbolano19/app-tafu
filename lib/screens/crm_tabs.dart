// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/tafu_models.dart';
import '../theme/tafu_theme.dart';
import '../utils/formatters.dart';
import '../widgets/tafu_widgets.dart';

class OrdersTab extends StatefulWidget {
  final List<OrderRecord> orders;
  final bool busy;
  final Future<void> Function(String orderId, String status) onUpdateStatus;

  const OrdersTab({
    super.key,
    required this.orders,
    required this.busy,
    required this.onUpdateStatus,
  });

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  String _query = '';
  String _mode = 'all';
  String _status = 'all';

  @override
  Widget build(BuildContext context) {
    final term = cleanText(_query).replaceFirst(RegExp(r'^#'), '');
    final visible = widget.orders.where((o) {
      if (_mode != 'all' && o.mode != _mode) return false;
      if (_status != 'all' && o.status != _status) return false;
      if (term.isNotEmpty) {
        final hay = cleanText('${o.id} ${o.name} ${o.phone} ${o.table}');
        return hay.contains(term);
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 280,
              child: TextFormField(
                initialValue: _query,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  labelText: 'Buscar pedido',
                  hintText: 'Número, nombre, teléfono o mesa',
                ),
              ),
            ),
            SizedBox(
              width: 190,
              child: DropdownButtonFormField<String>(
                initialValue: _mode,
                decoration: const InputDecoration(labelText: 'Modalidad'),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Todas')),
                  DropdownMenuItem(value: 'mesa', child: Text('En mesa')),
                  DropdownMenuItem(value: 'domicilio', child: Text('Domicilio')),
                  DropdownMenuItem(value: 'mostrador', child: Text('Mostrador')),
                ],
                onChanged: (v) => setState(() => _mode = v ?? 'all'),
              ),
            ),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Estado'),
                items: [
                  const DropdownMenuItem(value: 'all', child: Text('Todos')),
                  for (final entry in orderStatusLabels.entries)
                    DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                ],
                onChanged: (v) => setState(() => _status = v ?? 'all'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (visible.isEmpty)
          TafuCard(
            padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 18),
            child: Column(
              children: [
                const Icon(Icons.assignment_outlined, size: 38, color: TafuColors.muted),
                const SizedBox(height: 10),
                Text(
                  widget.orders.isNotEmpty
                      ? 'No hay pedidos con esos filtros'
                      : 'Aún no hay pedidos',
                  style: TafuTheme.serif(22),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Los pedidos de la carta aparecerán aquí.',
                  style: TextStyle(color: TafuColors.muted),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: visible.map((order) {
              final next = nextOrderStatus[order.status];
              final title = order.mode == 'mesa'
                  ? 'Mesa ${order.table}'
                  : (order.mode == 'mostrador' ? 'Mostrador' : 'Domicilio');
              return SizedBox(
                width: MediaQuery.sizeOf(context).width <= 760 ? double.infinity : 370,
                child: TafuCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: Text(title, style: TafuTheme.serif(22))),
                          TafuStatusBadge(
                            label: orderStatusLabels[order.status] ?? order.status,
                            positive: order.status == 'listo' || order.status == 'entregado',
                            danger: order.status == 'cancelado',
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${order.name.isEmpty ? 'Cliente' : order.name} · ${formatColombiaDateTime(order.createdAt)}',
                        style: const TextStyle(color: TafuColors.muted, fontSize: 13.5),
                      ),
                      if (order.phone.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: TafuColors.cream,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${order.address} · ${order.neighborhood}'),
                              Text(order.phone, style: const TextStyle(fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      for (final item in order.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${item.quantity} × ${productLabel(item.name, item.variantName)}',
                                    ),
                                    if (item.sku.isNotEmpty)
                                      Text(
                                        item.sku,
                                        style: const TextStyle(
                                          color: TafuColors.muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text(formatCop(item.price * item.quantity)),
                            ],
                          ),
                        ),
                      if (order.notes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          order.notes,
                          style: const TextStyle(
                            fontStyle: FontStyle.italic,
                            color: TafuColors.muted,
                          ),
                        ),
                      ],
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Pedido #${order.id}'),
                          Text(
                            formatCop(order.total),
                            style: TafuTheme.serif(17, color: TafuColors.accent),
                          ),
                        ],
                      ),
                      if (order.receiptNumber.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Comprobante ${order.receiptNumber}${order.fiscalNumber.isNotEmpty ? ' · Documento fiscal ${order.fiscalNumber}' : ''}',
                          style: const TextStyle(color: TafuColors.muted, fontSize: 13),
                        ),
                      ],
                      if (next != null) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton(
                              onPressed: widget.busy
                                  ? null
                                  : () => widget.onUpdateStatus(order.id, next.$1),
                              child: Text(next.$2),
                            ),
                            if (order.receiptNumber.isEmpty)
                              OutlinedButton(
                                onPressed: widget.busy
                                    ? null
                                    : () => widget.onUpdateStatus(order.id, 'cancelado'),
                                child: const Text('Cancelar pedido'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class ContactsTab extends StatelessWidget {
  final List<ContactRecord> contacts;

  const ContactsTab({super.key, required this.contacts});

  @override
  Widget build(BuildContext context) {
    if (contacts.isEmpty) {
      return TafuCard(
        padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 18),
        child: Column(
          children: [
            const Icon(Icons.people_outline, size: 38, color: TafuColors.muted),
            const SizedBox(height: 10),
            Text('Aún no hay clientes registrados', style: TafuTheme.serif(22)),
            const SizedBox(height: 6),
            const Text(
              'Los contactos aparecen al confirmar pedidos de domicilio.',
              style: TextStyle(color: TafuColors.muted),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: contacts.map((contact) {
        return SizedBox(
          width: MediaQuery.sizeOf(context).width <= 760 ? double.infinity : 340,
          child: TafuCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(contact.name, style: TafuTheme.serif(22)),
                const SizedBox(height: 6),
                Text(
                  '${contact.orders} ${contact.orders == 1 ? 'pedido confirmado' : 'pedidos confirmados'}',
                ),
                const SizedBox(height: 4),
                Text(
                  'Último pedido · ${formatColombiaDateTime(contact.lastOrder)}',
                  style: const TextStyle(color: TafuColors.muted, fontSize: 13.5),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse('https://wa.me/${contact.phone}'),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.chat_outlined, size: 18),
                  label: Text(contact.phone),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
