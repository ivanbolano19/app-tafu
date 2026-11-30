import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/tafu_repository.dart';
import '../models/tafu_models.dart';
import '../theme/tafu_theme.dart';
import '../widgets/tafu_widgets.dart';
import 'access_view.dart';
import 'catalog_tab.dart';
import 'crm_tabs.dart';
import 'pos_tab.dart';
import 'profile_tab.dart';

class RestaurantScreen extends StatefulWidget {
  final bool initialRegister;

  const RestaurantScreen({super.key, this.initialRegister = false});

  @override
  State<RestaurantScreen> createState() => _RestaurantScreenState();
}

class _RestaurantScreenState extends State<RestaurantScreen> {
  PanelData? _data;
  String _access = 'loading'; // loading, login, ready, retry
  String _tab = 'pedidos';
  bool _busy = false;
  String _error = '';
  String _notice = '';
  Timer? _pollTimer;

  static const _tabs = [
    ('pedidos', 'Pedidos', Icons.assignment_outlined),
    ('clientes', 'Clientes', Icons.people_outline),
    ('catalogo', 'Catálogo', Icons.restaurant_menu),
    ('pos', 'Punto de venta', Icons.receipt_long_outlined),
    ('perfil', 'Perfil y QR', Icons.storefront_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _refresh();
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!_busy && _access == 'ready' && ['pedidos', 'clientes', 'pos'].contains(_tab)) {
        _refresh();
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final panel = await TafuRepository.instance.loadPanel();
      if (!mounted) return;
      setState(() {
        _data = panel;
        _access = 'ready';
      });
    } on TafuApiException catch (e) {
      if (!mounted) return;
      if (e.status == 401) {
        setState(() {
          _data = null;
          _access = 'login';
        });
      } else {
        setState(() {
          _error = e.message;
          _access = _access == 'ready' ? 'ready' : 'retry';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _access = _access == 'ready' ? 'ready' : 'retry';
      });
    }
  }

  Future<T?> _run<T>(Future<T> Function() action, {String? successMsg}) async {
    if (_busy) return null;
    setState(() {
      _busy = true;
      _error = '';
      _notice = '';
    });
    try {
      final res = await action();
      if (mounted && successMsg != null) setState(() => _notice = successMsg);
      return res;
    } on TafuApiException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
        if (_access == 'ready' && e.status == 401) {
          setState(() {
            _data = null;
            _access = 'login';
          });
        } else if (_access == 'ready' && e.status == 409) {
          await _refresh();
        }
      }
      return null;
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final restaurant = _data?.restaurant;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TafuHeader(
              elevatedBg: true,
              trailing: restaurant != null
                  ? OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(() async {
                                await TafuRepository.instance.logoutRestaurant();
                                if (mounted) {
                                  setState(() {
                                    _data = null;
                                    _access = 'login';
                                    _tab = 'pedidos';
                                  });
                                }
                              }),
                      child: const Text('Salir'),
                    )
                  : null,
            ),
            TafuPageShell(
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.sizeOf(context).width <= 600 ? 14 : 36,
                vertical: 22,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error.isNotEmpty) TafuNoticeBanner(message: _error, isError: true),
                  if (_notice.isNotEmpty) TafuNoticeBanner(message: _notice),
                  if (_access == 'loading')
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Abriendo el panel…'),
                        ],
                      ),
                    ),
                  if (_access == 'retry')
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ElevatedButton(
                        onPressed: () => _run(_refresh),
                        child: const Text('Reintentar'),
                      ),
                    ),
                  if (_access == 'login')
                    AccessView(
                      initialRegister: widget.initialRegister,
                      busy: _busy,
                      onSubmit: ({
                        required register,
                        required name,
                        required slug,
                        required email,
                        required password,
                      }) async {
                        await _run(() async {
                          if (register) {
                            await TafuRepository.instance.registerRestaurant(
                              name: name,
                              slug: slug,
                              email: email,
                              password: password,
                            );
                            if (mounted) setState(() => _tab = 'catalogo');
                          } else {
                            await TafuRepository.instance.loginRestaurant(
                              email: email,
                              password: password,
                            );
                          }
                          await _refresh();
                        });
                      },
                    ),
                  if (restaurant != null) ...[
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text(restaurant.name, style: TafuTheme.serif(36)),
                        TafuStatusBadge(
                          label: restaurant.published ? 'Carta publicada' : 'Carta en borrador',
                          positive: restaurant.published,
                        ),
                      ],
                    ),
                    if (!restaurant.published) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Agrega una categoría y un producto visible. Luego publica la carta en Perfil y QR.',
                        style: TextStyle(color: TafuColors.muted),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final (id, label, icon) in _tabs) ...[
                                  TafuFilterPill(
                                    label: label,
                                    icon: icon,
                                    selected: _tab == id,
                                    onTap: () => setState(() {
                                      _tab = id;
                                      _error = '';
                                      _notice = '';
                                    }),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (_tab == 'pedidos')
                          IconButton(
                            onPressed: _busy ? null : () => _run(_refresh),
                            icon: const Icon(Icons.refresh),
                            tooltip: 'Actualizar pedidos',
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (_tab == 'pedidos')
                      OrdersTab(
                        orders: _data!.orders,
                        busy: _busy,
                        onUpdateStatus: (orderId, status) async {
                          await _run(() async {
                            await TafuRepository.instance.updateOrderStatus(orderId, status);
                            await _refresh();
                          }, successMsg: 'Cambios guardados.');
                        },
                      ),
                    if (_tab == 'clientes') ContactsTab(contacts: _data!.contacts),
                    if (_tab == 'catalogo')
                      CatalogTab(
                        restaurant: restaurant,
                        busy: _busy,
                        onSaveDish: ({
                          id,
                          required name,
                          required description,
                          required category,
                          required price,
                          required sku,
                          required taxType,
                          required taxRate,
                          required variantes,
                          required image,
                          required available,
                        }) async {
                          final ok = await _run<bool>(() async {
                            await TafuRepository.instance.saveDish(
                              id: id,
                              name: name,
                              description: description,
                              category: category,
                              price: price,
                              sku: sku,
                              taxType: taxType,
                              taxRate: taxRate,
                              variantes: variantes,
                              image: image,
                              available: available,
                            );
                            await _refresh();
                            return true;
                          }, successMsg: 'Cambios guardados.');
                          return ok == true;
                        },
                        onSaveCategory: ({id, required name}) async {
                          final ok = await _run<bool>(() async {
                            await TafuRepository.instance.saveCategory(id: id, name: name);
                            await _refresh();
                            return true;
                          }, successMsg: 'Cambios guardados.');
                          return ok == true;
                        },
                        onMoveCategory: (id, direction) async {
                          await _run(() async {
                            await TafuRepository.instance.moveCategory(id, direction);
                            await _refresh();
                          }, successMsg: 'Cambios guardados.');
                        },
                      ),
                    if (_tab == 'pos')
                      PosTab(
                        restaurant: restaurant,
                        orders: _data!.orders,
                        busy: _busy,
                        onRefreshParent: _refresh,
                        onRunAction: _run,
                        onSaveBilling: (config) => _run<BillingConfig>(() async {
                          final saved = await TafuRepository.instance.saveBillingConfig(config);
                          await _refresh();
                          return saved;
                        }, successMsg: 'Cambios guardados.'),
                      ),
                    if (_tab == 'perfil')
                      ProfileTab(
                        restaurant: restaurant,
                        links: _data!.links,
                        busy: _busy,
                        onSaveProfile: ({
                          required name,
                          required location,
                          required city,
                          required hours,
                          required description,
                          required image,
                          required whatsapp,
                          required delivery,
                          required published,
                        }) =>
                            _run<RestaurantData>(() async {
                          final updated = await TafuRepository.instance.saveProfile(
                            name: name,
                            location: location,
                            city: city,
                            hours: hours,
                            description: description,
                            image: image,
                            whatsapp: whatsapp,
                            delivery: delivery,
                            published: published,
                          );
                          await _refresh();
                          return updated;
                        }, successMsg: 'Cambios guardados.'),
                        onSaveBilling: (config) => _run<BillingConfig>(() async {
                          final saved = await TafuRepository.instance.saveBillingConfig(config);
                          await _refresh();
                          return saved;
                        }, successMsg: 'Cambios guardados.'),
                      ),
                    const SizedBox(height: 48),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
