// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../data/tafu_repository.dart';
import '../models/tafu_models.dart';
import '../theme/tafu_theme.dart';
import '../utils/formatters.dart';
import '../widgets/tafu_widgets.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  List<DirectoryEntry>? _cards;
  String _query = '';
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await TafuRepository.instance.listDirectory();
      if (!mounted) return;
      setState(() {
        _cards = list;
        _error = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width <= 650;
    final term = cleanText(_query);
    final matches = _cards?.where((item) {
      final hay = cleanText('${item.name} ${item.location} ${item.city} ${item.description}');
      return hay.contains(term);
    }).toList();

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TafuHeader(
              trailing: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TafuColors.rust,
                  foregroundColor: const Color(0xFFFFF9F3),
                ),
                onPressed: () => Navigator.of(context).pushNamed('/restaurante'),
                icon: const Icon(Icons.storefront_outlined, size: 18),
                label: const Text('Soy restaurante'),
              ),
            ),
            TafuPageShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 14,
                    children: [
                      Text(
                        'Explora pizzerías',
                        style: TafuTheme.serif(isMobile ? 36 : 56, height: 1.0),
                      ),
                      SizedBox(
                        width: isMobile ? double.infinity : 390,
                        child: TafuSearchField(
                          value: _query,
                          placeholder: 'Nombre o ubicación',
                          onChanged: (v) => setState(() => _query = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_error.isNotEmpty) TafuNoticeBanner(message: _error, isError: true),
                  if (_cards == null && _error.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Cargando cartas…'),
                        ],
                      ),
                    ),
                  if (matches != null && matches.isNotEmpty)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = (constraints.maxWidth / 270).floor().clamp(1, 4);
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            crossAxisSpacing: 20,
                            mainAxisSpacing: 20,
                            childAspectRatio: 0.92,
                          ),
                          itemCount: matches.length,
                          itemBuilder: (context, index) => _DirectoryCard(
                            entry: matches[index],
                            onTap: () => Navigator.of(context)
                                .pushNamed('/carta/${matches[index].slug}'),
                          ),
                        );
                      },
                    ),
                  if (matches != null && matches.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 18),
                      decoration: BoxDecoration(
                        border: Border.all(color: TafuColors.line),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.restaurant_outlined, size: 30, color: TafuColors.muted),
                          const SizedBox(height: 10),
                          Text(
                            _cards!.isNotEmpty
                                ? 'No hay cartas con esa búsqueda.'
                                : 'Todavía no hay pizzerías con carta publicada.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: TafuColors.muted, fontSize: 15),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 30),
                  Container(
                    margin: const EdgeInsets.only(bottom: 56),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: TafuColors.peachBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 220, maxWidth: 520),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Área de restaurantes', style: TafuTheme.serif(24)),
                              const SizedBox(height: 6),
                              const Text(
                                'Gestiona tu carta, tus pedidos y tu caja.',
                                style: TextStyle(fontSize: 15),
                              ),
                            ],
                          ),
                        ),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            OutlinedButton(
                              onPressed: () =>
                                  Navigator.of(context).pushNamed('/restaurante'),
                              child: const Text('Entrar al panel'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TafuColors.rust,
                                foregroundColor: const Color(0xFFFFF9F3),
                              ),
                              onPressed: () => Navigator.of(context)
                                  .pushNamed('/restaurante?registro=1'),
                              child: const Text('Registrar restaurante'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DirectoryCard extends StatelessWidget {
  final DirectoryEntry entry;
  final VoidCallback onTap;

  const _DirectoryCard({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final location = [entry.location, entry.city].where((s) => s.isNotEmpty).join(' · ');
    return Material(
      color: TafuColors.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: TafuColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 124,
              child: ColoredBox(
                color: TafuColors.paperWarm,
                child: TafuPhoto(src: entry.image, fit: BoxFit.cover),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TafuTheme.serif(20),
                    ),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined,
                              size: 15, color: TafuColors.muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: TafuColors.muted, fontSize: 13.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (entry.description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        entry.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, height: 1.35),
                      ),
                    ],
                    const Spacer(),
                    const Text(
                      'Ver carta',
                      style: TextStyle(
                        color: TafuColors.greenDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
