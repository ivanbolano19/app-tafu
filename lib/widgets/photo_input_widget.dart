import 'package:file_picker/file_picker.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/tafu_repository.dart';
import '../theme/tafu_theme.dart';
import '../widgets/tafu_widgets.dart';

class PhotoInputWidget extends StatefulWidget {
  final String image;
  final String type; // 'producto' or 'perfil'
  final bool busy;
  final ValueChanged<bool> onBusyChanged;
  final ValueChanged<String> onChanged;

  const PhotoInputWidget({
    super.key,
    required this.image,
    required this.type,
    required this.busy,
    required this.onBusyChanged,
    required this.onChanged,
  });

  @override
  State<PhotoInputWidget> createState() => _PhotoInputWidgetState();
}

class _PhotoInputWidgetState extends State<PhotoInputWidget> {
  String _error = '';

  Future<void> _pick() async {
    setState(() => _error = '');
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'avif'],
      withData: true,
    );
    if (!mounted || result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      setState(() => _error = 'No se pudo leer la imagen seleccionada.');
      return;
    }
    if (bytes.length > 12 * 1024 * 1024) {
      setState(() => _error = 'La foto debe pesar hasta 12 MB.');
      return;
    }

    final ext = (file.extension ?? 'png').toLowerCase();
    final mime = switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'avif' => 'image/avif',
      _ => 'image/png',
    };

    widget.onBusyChanged(true);
    try {
      final url = await TafuRepository.instance.uploadPhoto(
        bytes: bytes,
        mimeType: mime,
        type: widget.type,
      );
      if (mounted) widget.onChanged(url);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) widget.onBusyChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cutout = widget.type == 'producto';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.image.isNotEmpty) ...[
          Container(
            height: 150,
            width: 190,
            decoration: BoxDecoration(
              color: cutout ? Colors.white : TafuColors.cream,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TafuColors.line),
            ),
            padding: const EdgeInsets.all(8),
            child: TafuPhoto(
              src: widget.image,
              fit: cutout ? BoxFit.contain : BoxFit.cover,
              borderRadius: 8,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: widget.busy ? null : _pick,
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: Text(
                widget.busy
                    ? 'Procesando foto…'
                    : (widget.image.isNotEmpty
                        ? 'Cambiar foto'
                        : cutout
                            ? 'Subir foto de la pizza'
                            : 'Subir foto'),
              ),
            ),
            if (widget.image.isNotEmpty)
              OutlinedButton.icon(
                onPressed: widget.busy
                    ? null
                    : () {
                        widget.onChanged('');
                        setState(() => _error = '');
                      },
                icon: const Icon(Icons.close, size: 18),
                label: const Text('Quitar'),
              ),
          ],
        ),
        if (cutout) ...[
          const SizedBox(height: 6),
          const Text(
            'Usa una foto cenital con una sola pizza, entera y bien iluminada. Tafu aísla la pizza. Revisa el recorte antes de guardar.',
            style: TextStyle(color: TafuColors.muted, fontSize: 13),
          ),
        ],
        if (_error.isNotEmpty) TafuNoticeBanner(message: _error, isError: true),
      ],
    );
  }
}
