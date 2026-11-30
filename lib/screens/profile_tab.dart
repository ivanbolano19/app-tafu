import 'dart:ui' as ui;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/tafu_models.dart';
import '../theme/tafu_theme.dart';
import '../utils/formatters.dart';
import '../utils/web_download.dart';
import '../widgets/photo_input_widget.dart';
import '../widgets/tafu_widgets.dart';
import '../widgets/restaurant_task_card.dart';

class ProfileTab extends StatefulWidget {
  final RestaurantData restaurant;
  final List<String> links;
  final bool busy;
  final bool openDetails;
  final Future<RestaurantData?> Function({
    required String name,
    required String location,
    required String city,
    required String hours,
    required String description,
    required String image,
    required String whatsapp,
    required bool delivery,
    required bool published,
  }) onSaveProfile;

  const ProfileTab({
    super.key,
    required this.restaurant,
    required this.links,
    required this.busy,
    required this.onSaveProfile,
    this.openDetails = false,
  });

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  late String _subTab;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _hoursCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _whatsappCtrl;
  late String _image;
  late bool _delivery;
  late bool _published;
  bool _uploading = false;

  // Share/QR state
  String _selectedBase = '';
  final _tableCtrl = TextEditingController();
  String _copiedMsg = '';

  @override
  void initState() {
    super.initState();
    _subTab = widget.openDetails ? 'local' : 'inicio';
    final r = widget.restaurant;
    _nameCtrl = TextEditingController(text: r.name);
    _locationCtrl = TextEditingController(text: r.location);
    _cityCtrl = TextEditingController(text: r.city);
    _hoursCtrl = TextEditingController(text: r.hours);
    _descCtrl = TextEditingController(text: r.description);
    _whatsappCtrl = TextEditingController(text: r.whatsapp);
    _image = r.image;
    _delivery = r.delivery;
    _published = r.published;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _cityCtrl.dispose();
    _hoursCtrl.dispose();
    _descCtrl.dispose();
    _whatsappCtrl.dispose();
    _tableCtrl.dispose();
    super.dispose();
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _copiedMsg = label);
  }

  Future<void> _downloadQr(String data, String filename) async {
    final painter = QrPainter(
      data: data,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      eyeStyle:
          const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Colors.black,
      ),
    );
    final imgData =
        await painter.toImageData(450, format: ui.ImageByteFormat.png);
    if (imgData != null) {
      downloadBytes(imgData.buffer.asUint8List(), filename, 'image/png');
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPublish = widget.restaurant.dishes.any((d) => d.available);
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    if (_subTab == 'inicio') {
      return Column(
        spacing: 12,
        children: [
          RestaurantTaskCard(
            icon: Icons.storefront_outlined,
            title: 'Datos y publicación',
            description:
                'Edita el perfil, la foto y la visibilidad de la carta',
            onTap: () => setState(() => _subTab = 'local'),
          ),
          RestaurantTaskCard(
            icon: Icons.qr_code_2,
            title: 'QR y enlaces',
            description: 'Comparte la carta y genera códigos para las mesas',
            onTap: () => setState(() => _subTab = 'enlaces'),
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
            onPressed: widget.busy || _uploading
                ? null
                : () => setState(() => _subTab = 'inicio'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Volver a perfil y QR'),
          ),
        ),
        const SizedBox(height: 12),
        if (_subTab == 'enlaces') _buildShareCard(),
        if (_subTab == 'local')
          isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: _buildProfileForm(canPublish)),
                    const SizedBox(width: 20),
                    Expanded(flex: 2, child: _buildPreviewCard()),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildProfileForm(canPublish),
                    const SizedBox(height: 18),
                    _buildPreviewCard(),
                  ],
                ),
      ],
    );
  }

  Widget _buildProfileForm(bool canPublish) {
    return TafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Perfil del restaurante', style: TafuTheme.serif(24)),
          const SizedBox(height: 14),
          Text('Información pública', style: TafuTheme.serif(18)),
          const SizedBox(height: 10),
          TextField(
            controller: _nameCtrl,
            maxLength: 80,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Nombre del local', counterText: ''),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _locationCtrl,
                  maxLength: 100,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Dirección o ubicación',
                    counterText: '',
                  ),
                ),
              ),
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _cityCtrl,
                  maxLength: 90,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Ciudad o municipio',
                    counterText: '',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _hoursCtrl,
            maxLength: 220,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Horarios de atención',
              hintText: 'Lun a sáb, 12:00 m. a 9:00 p. m.',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            maxLength: 220,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Descripción del local',
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),
          PhotoInputWidget(
            image: _image,
            type: 'perfil',
            busy: _uploading,
            onBusyChanged: (b) => setState(() => _uploading = b),
            onChanged: (img) => setState(() => _image = img),
          ),
          const SizedBox(height: 18),
          Text('Pedidos y publicación', style: TafuTheme.serif(18)),
          const SizedBox(height: 10),
          TextField(
            controller: _whatsappCtrl,
            maxLength: 27,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'WhatsApp con indicativo',
              hintText: '+57 3XX XXX XXXX',
              counterText: '',
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _delivery,
            onChanged: (v) => setState(() => _delivery = v ?? false),
            title: const Text('Habilitar pedidos a domicilio por WhatsApp'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _published,
            onChanged: (!canPublish && !_published)
                ? null
                : (v) => setState(() => _published = v ?? false),
            title: const Text('Publicar la carta'),
          ),
          if (!canPublish && !_published)
            const Text(
              'Agrega al menos un producto visible en Catálogo para publicar.',
              style: TextStyle(color: TafuColors.muted, fontSize: 13.5),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: (widget.busy || _uploading || (_published && !canPublish))
                  ? null
                  : () async {
                      final updated = await widget.onSaveProfile(
                        name: _nameCtrl.text,
                        location: _locationCtrl.text,
                        city: _cityCtrl.text,
                        hours: _hoursCtrl.text,
                        description: _descCtrl.text,
                        image: _image,
                        whatsapp: _whatsappCtrl.text,
                        delivery: _delivery,
                        published: _published,
                      );
                      if (updated != null && mounted) {
                        setState(() {
                          _whatsappCtrl.text = updated.whatsapp;
                          _published = updated.published;
                        });
                      }
                    },
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text('Guardar perfil'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard() {
    final address = [_locationCtrl.text.trim(), _cityCtrl.text.trim()]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    return TafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Vista previa de la carta', style: TafuTheme.serif(22)),
          const SizedBox(height: 12),
          if (_image.isNotEmpty) ...[
            TafuPhoto(src: _image, height: 150, width: double.infinity, borderRadius: 12),
            const SizedBox(height: 12),
          ],
          Text(
            _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'Nombre del restaurante',
            style: TafuTheme.serif(24),
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 16, color: TafuColors.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(address)),
              ],
            ),
          ],
          if (_descCtrl.text.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_descCtrl.text.trim()),
          ],
          if (_hoursCtrl.text.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.schedule, size: 16, color: TafuColors.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(_hoursCtrl.text.trim())),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TafuStatusBadge(
            label: widget.restaurant.published ? 'Carta publicada' : 'Carta sin publicar',
            positive: widget.restaurant.published,
          ),
        ],
      ),
    );
  }

  Widget _buildShareCard() {
    final base = widget.links.contains(_selectedBase)
        ? _selectedBase
        : (widget.links.isNotEmpty ? widget.links.first : currentOrigin());
    final path = '/carta/${widget.restaurant.slug}';
    final cleanBase = base.replaceAll(RegExp(r'/+$'), '');
    final general = '$cleanBase$path';
    final table = _tableCtrl.text.trim();
    final validTable = table.isEmpty || isValidTable(table);
    final qrUrl = table.isNotEmpty
        ? '$general?mesa=${Uri.encodeQueryComponent(table)}'
        : '$general?origen=qr';

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: TafuCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.qr_code_2, size: 24, color: TafuColors.green),
                const SizedBox(width: 8),
                Text('QR y enlaces', style: TafuTheme.serif(24)),
              ],
            ),
            const SizedBox(height: 12),
            if (!widget.restaurant.published)
              const Text(
                'Publica la carta para generar el QR y compartir el enlace.',
                style: TextStyle(color: TafuColors.muted),
              )
            else ...[
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pushNamed(path),
                  icon: const Icon(Icons.open_in_new, size: 17),
                  label: const Text('Abrir carta en este equipo'),
                ),
              ),
              const SizedBox(height: 14),
              if (widget.links.length > 1) ...[
                DropdownButtonFormField<String>(
                  initialValue: base,
                  decoration: const InputDecoration(labelText: 'Dirección de la carta'),
                  items: widget.links
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) => setState(() {
                    _selectedBase = v ?? '';
                    _copiedMsg = '';
                  }),
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                readOnly: true,
                key: ValueKey('general-$general'),
                initialValue: general,
                decoration: const InputDecoration(labelText: 'Enlace general para WhatsApp'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _copy(general, 'Enlace general copiado.'),
                    icon: const Icon(Icons.link, size: 17),
                    label: const Text('Copiar enlace'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(
                        'https://wa.me/?text=${Uri.encodeComponent('Esta es nuestra carta: $general')}',
                      ),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.chat_outlined, size: 17),
                    label: const Text('Compartir'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _tableCtrl,
                maxLength: 12,
                onChanged: (_) => setState(() => _copiedMsg = ''),
                decoration: const InputDecoration(
                  labelText: 'Mesa para el QR',
                  hintText: 'Vacío para un QR general',
                  counterText: '',
                ),
              ),
              if (!validTable)
                const TafuNoticeBanner(
                  message: 'Escribe un número o nombre de mesa válido.',
                  isError: true,
                ),
              if (table.isNotEmpty && validTable) ...[
                const SizedBox(height: 10),
                TextFormField(
                  readOnly: true,
                  key: ValueKey('table-$qrUrl'),
                  initialValue: qrUrl,
                  decoration: const InputDecoration(labelText: 'Enlace de mesa'),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: () => _copy(qrUrl, 'Enlace de mesa copiado.'),
                    child: const Text('Copiar enlace de mesa'),
                  ),
                ),
              ],
              if (validTable) ...[
                const SizedBox(height: 18),
                Center(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: TafuColors.line),
                        ),
                        child: QrImageView(
                          data: qrUrl,
                          size: 220,
                          backgroundColor: Colors.white,
                          errorCorrectionLevel: QrErrorCorrectLevel.M,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () => _downloadQr(
                          qrUrl,
                          '${widget.restaurant.slug}${table.isNotEmpty ? '-mesa-$table' : '-carta'}-qr.png',
                        ),
                        icon: const Icon(Icons.download, size: 18),
                        label: const Text('Descargar QR'),
                      ),
                    ],
                  ),
                ),
              ],
              if (_copiedMsg.isNotEmpty) TafuNoticeBanner(message: _copiedMsg),
            ],
          ],
        ),
      ),
    );
  }
}
