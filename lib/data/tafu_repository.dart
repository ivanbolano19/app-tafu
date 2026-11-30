import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/tafu_models.dart';
import '../utils/formatters.dart';
import '../utils/web_download.dart';

class TafuApiException implements Exception {
  final String message;
  final int status;

  const TafuApiException(this.message, {this.status = 400});

  @override
  String toString() => message;
}

/// Dual-mode Tafu repository:
/// - Automatically uses the Tafu Node/Firebase REST API (`/api/*` or `TAFU_API_URL`)
///   when reachable.
/// - Seamlessly falls back to a complete local browser persistence engine
///   (`SharedPreferences`) when running standalone (`flutter run -d chrome`,
///   `flutter run -d web-server`, or static Netlify hosting).
class TafuRepository {
  TafuRepository._();
  static final TafuRepository instance = TafuRepository._();

  static const String _configuredApiUrl =
      String.fromEnvironment('TAFU_API_URL', defaultValue: '');
  static const String _dbKey = 'tafu_flutter_db_v3';
  static const String _sessionKey = 'tafu_flutter_session_v3';

  bool? _useRemoteApi;

  String get _apiBase {
    if (_configuredApiUrl.isNotEmpty) {
      return _configuredApiUrl.replaceAll(RegExp(r'/+$'), '');
    }
    return '';
  }

  Future<bool> _hasRemoteApi() async {
    if (_useRemoteApi != null) return _useRemoteApi!;
    try {
      final uri = Uri.parse('$_apiBase/api/health');
      final response = await http.get(uri).timeout(const Duration(milliseconds: 900));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['app'] == 'tafu') {
          _useRemoteApi = true;
          return true;
        }
      }
    } catch (_) {
      // Static web / Netlify / standalone Chrome mode
    }
    _useRemoteApi = false;
    return false;
  }

  Future<dynamic> _remoteRequest(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? data,
    Uint8List? bytes,
    String? contentType,
  }) async {
    final uri = Uri.parse('$_apiBase/api$path');
    final headers = <String, String>{};
    if (method != 'GET' && method != 'HEAD') {
      headers['X-Tafu-Request'] = '1';
    }
    http.Response response;
    if (bytes != null) {
      headers['Content-Type'] = contentType ?? 'application/octet-stream';
      response = await http.post(uri, headers: headers, body: bytes);
    } else if (method == 'GET') {
      response = await http.get(uri, headers: headers);
    } else {
      if (data != null) headers['Content-Type'] = 'application/json';
      final body = data != null ? jsonEncode(data) : null;
      switch (method) {
        case 'POST':
          response = await http.post(uri, headers: headers, body: body);
          break;
        case 'PUT':
          response = await http.put(uri, headers: headers, body: body);
          break;
        case 'PATCH':
          response = await http.patch(uri, headers: headers, body: body);
          break;
        case 'DELETE':
          response = await http.delete(uri, headers: headers, body: body);
          break;
        default:
          response = await http.get(uri, headers: headers);
      }
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = response.body;
    }
    if (response.statusCode >= 400) {
      throw TafuApiException(
        decoded is String && decoded.isNotEmpty ? decoded : 'Ocurrió un error.',
        status: response.statusCode,
      );
    }
    return decoded;
  }

  // ---- Local DB helpers ----

  Future<Map<String, dynamic>> _readLocalDb() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_dbKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        map.putIfAbsent('accounts', () => <dynamic>[]);
        map.putIfAbsent('restaurants', () => <dynamic>[]);
        map.putIfAbsent('orders', () => <dynamic>[]);
        map.putIfAbsent('shifts', () => <dynamic>[]);
        map.putIfAbsent('receipts', () => <dynamic>[]);
        return map;
      } catch (_) {}
    }
    return {
      'accounts': <dynamic>[],
      'restaurants': <dynamic>[],
      'orders': <dynamic>[],
      'shifts': <dynamic>[],
      'receipts': <dynamic>[],
    };
  }

  Future<void> _saveLocalDb(Map<String, dynamic> db) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dbKey, jsonEncode(db));
  }

  Future<String?> _getSessionRestaurantId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_sessionKey);
  }

  Future<void> _setSessionRestaurantId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_sessionKey);
    } else {
      await prefs.setString(_sessionKey, id);
    }
  }

  Future<Map<String, dynamic>> _requireLocalRestaurant(Map<String, dynamic> db) async {
    final id = await _getSessionRestaurantId();
    if (id == null) throw const TafuApiException('Inicia sesión para continuar.', status: 401);
    final restaurants = (db['restaurants'] as List).cast<Map<String, dynamic>>();
    final found = restaurants.where((r) => r['id'] == id).firstOrNull;
    if (found == null) {
      await _setSessionRestaurantId(null);
      throw const TafuApiException('Sesión vencida. Inicia sesión de nuevo.', status: 401);
    }
    return found;
  }

  // ---- Public client endpoints ----

  Future<List<DirectoryEntry>> listDirectory() async {
    if (await _hasRemoteApi()) {
      final list = await _remoteRequest('/cartas') as List;
      return list
          .map((e) => DirectoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final db = await _readLocalDb();
    final restaurants = (db['restaurants'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((r) => r['published'] == true)
        .toList();
    return restaurants
        .map((r) => DirectoryEntry(
              slug: (r['slug'] ?? '').toString(),
              name: (r['name'] ?? '').toString(),
              location: (r['location'] ?? '').toString(),
              city: (r['city'] ?? '').toString(),
              description: (r['description'] ?? '').toString(),
              image: (r['image'] ?? '').toString(),
            ))
        .toList();
  }

  Future<RestaurantData> getPublicMenu(String slug) async {
    if (await _hasRemoteApi()) {
      final map = await _remoteRequest('/cliente/$slug') as Map;
      return RestaurantData.fromJson(Map<String, dynamic>.from(map));
    }
    final db = await _readLocalDb();
    final raw = (db['restaurants'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((r) => r['slug'] == slug && r['published'] == true)
        .firstOrNull;
    if (raw == null) {
      throw const TafuApiException('No encontramos una carta publicada en este enlace.', status: 404);
    }
    final full = RestaurantData.fromJson(raw);
    return RestaurantData(
      id: full.id,
      slug: full.slug,
      name: full.name,
      location: full.location,
      city: full.city,
      hours: full.hours,
      description: full.description,
      image: full.image,
      whatsapp: full.whatsapp,
      delivery: full.delivery,
      published: full.published,
      categories: full.categories,
      dishes: full.dishes.where((d) => d.available).toList(),
      billing: full.billing,
    );
  }

  Future<OrderRecord> submitClientOrder({
    required String restaurantSlug,
    required String mode,
    required String name,
    required String table,
    required String phone,
    required String address,
    required String neighborhood,
    required String notes,
    required List<Map<String, dynamic>> items,
    required String requestId,
  }) async {
    if (await _hasRemoteApi()) {
      final map = await _remoteRequest(
        '/cliente/$restaurantSlug/pedidos',
        method: 'POST',
        data: {
          'mode': mode,
          'name': name,
          'table': table,
          'phone': phone,
          'address': address,
          'neighborhood': neighborhood,
          'notes': notes,
          'items': items,
          'requestId': requestId,
        },
      ) as Map;
      return OrderRecord.fromJson(Map<String, dynamic>.from(map));
    }

    final db = await _readLocalDb();
    final rawRestaurant = (db['restaurants'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((r) => r['slug'] == restaurantSlug && r['published'] == true)
        .firstOrNull;
    if (rawRestaurant == null) {
      throw const TafuApiException('Este restaurante no está disponible.', status: 404);
    }
    final restaurant = RestaurantData.fromJson(rawRestaurant);
    final orders = (db['orders'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

    final duplicate = orders
        .where((o) => o['restaurantId'] == restaurant.id && o['requestId'] == requestId)
        .firstOrNull;
    if (duplicate != null) return OrderRecord.fromJson(duplicate);

    if (mode != 'mesa' && mode != 'domicilio') {
      throw const TafuApiException('Elige una modalidad de pedido.');
    }
    final cleanName = sanitizeField(name, 80);
    final cleanTable = mode == 'mesa' ? sanitizeField(table, 12) : '';
    final cleanPhone = mode == 'domicilio' ? normalizePhone(phone) : '';
    final cleanAddress = mode == 'domicilio' ? sanitizeField(address, 140) : '';
    final cleanNeighborhood = mode == 'domicilio' ? sanitizeField(neighborhood, 80) : '';
    final cleanNotes = sanitizeField(notes, 350);

    if (cleanName.isEmpty) throw const TafuApiException('Escribe tu nombre.');
    if (mode == 'mesa' && !isValidTable(cleanTable)) {
      throw const TafuApiException('Escribe el número o nombre de la mesa.');
    }
    if (mode == 'domicilio' && (!restaurant.delivery || restaurant.whatsapp.isEmpty)) {
      throw const TafuApiException('Este restaurante no tiene domicilio habilitado.', status: 409);
    }
    if (mode == 'domicilio' &&
        (!isValidPhone(cleanPhone) || cleanAddress.isEmpty || cleanNeighborhood.isEmpty)) {
      throw const TafuApiException('Completa el teléfono, la dirección y el barrio.');
    }

    final resolvedItems = _resolveOrderLines(restaurant, items);
    final total = resolvedItems.fold<int>(0, (sum, line) => sum + line.price * line.quantity);
    final orderId = generateHexId(5, upper: true);

    var whatsappUrl = '';
    if (mode == 'domicilio') {
      final msgLines = <String>[
        'Hola, ${restaurant.name}. Quisiera confirmar el pedido #$orderId a domicilio.',
        '',
        ...resolvedItems.map(
          (i) => '• ${i.quantity} × ${productLabel(i.name, i.variantName)} — ${formatCop(i.price * i.quantity)}',
        ),
        '',
        'Subtotal de la carta: ${formatCop(total)}',
        'Nombre: $cleanName',
        'Teléfono: $cleanPhone',
        'Dirección: $cleanAddress',
        'Barrio: $cleanNeighborhood',
        if (cleanNotes.isNotEmpty) 'Observaciones: $cleanNotes',
        '',
        '¿Me confirman el costo de envío y el tiempo estimado?',
      ];
      whatsappUrl =
          'https://wa.me/${digitsOnly(restaurant.whatsapp)}?text=${Uri.encodeComponent(msgLines.join('\n'))}';
    }

    final order = OrderRecord(
      id: orderId,
      requestId: requestId,
      restaurantId: restaurant.id,
      mode: mode,
      name: cleanName,
      table: cleanTable,
      phone: cleanPhone,
      address: cleanAddress,
      neighborhood: cleanNeighborhood,
      notes: cleanNotes,
      items: resolvedItems,
      total: total,
      status: mode == 'mesa' ? 'recibido' : 'pendiente',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      whatsappUrl: whatsappUrl,
    );

    db['orders'] = [order.toJson(), ...orders];
    await _saveLocalDb(db);
    return order;
  }

  List<OrderLineItem> _resolveOrderLines(
    RestaurantData restaurant,
    List<Map<String, dynamic>> rawItems,
  ) {
    if (rawItems.isEmpty) {
      throw const TafuApiException('Agrega al menos un producto al pedido.');
    }
    final result = <OrderLineItem>[];
    for (final raw in rawItems) {
      final dishId = (raw['id'] ?? '').toString();
      final variantId = (raw['variantId'] ?? '').toString();
      final qty = (raw['quantity'] as num?)?.round() ?? 0;
      if (qty < 1 || qty > 20) {
        throw const TafuApiException('Cantidad inválida en el pedido.');
      }
      final dish = restaurant.dishes.where((d) => d.id == dishId && d.available).firstOrNull;
      if (dish == null) {
        throw const TafuApiException(
          'Uno de los productos ya no está disponible. Actualizamos la carta.',
          status: 409,
        );
      }
      final option = dish.opciones.where((o) => o.id == variantId).firstOrNull;
      if (option == null) {
        throw const TafuApiException(
          'Una variante seleccionada cambió. Actualizamos la carta.',
          status: 409,
        );
      }
      result.add(OrderLineItem(
        id: dish.id,
        variantId: option.id,
        name: dish.name,
        variantName: option.nombre,
        sku: option.sku,
        productSku: dish.sku,
        price: option.precio,
        quantity: qty,
        taxType: dish.taxType,
        taxRate: dish.taxRate,
      ));
    }
    return result;
  }

  // ---- Restaurant Auth & Panel ----

  Future<void> registerRestaurant({
    required String name,
    required String slug,
    required String email,
    required String password,
  }) async {
    if (await _hasRemoteApi()) {
      await _remoteRequest(
        '/restaurante/registro',
        method: 'POST',
        data: {'name': name, 'slug': slug, 'email': email, 'password': password},
      );
      return;
    }

    final cleanName = sanitizeField(name, 80);
    final cleanSlug = slugify(slug.isNotEmpty ? slug : cleanName);
    final cleanEmail = sanitizeField(email, 160).toLowerCase();

    if (cleanName.isEmpty) throw const TafuApiException('Escribe el nombre del restaurante.');
    if (cleanSlug.length < 2) {
      throw const TafuApiException('Escribe un nombre válido para el enlace.');
    }
    if (!isValidEmail(cleanEmail)) throw const TafuApiException('Escribe un correo válido.');
    if (password.length < 10) {
      throw const TafuApiException('La contraseña debe tener al menos 10 caracteres.');
    }

    final db = await _readLocalDb();
    final accounts =
        (db['accounts'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final restaurants =
        (db['restaurants'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

    if (accounts.any((a) => a['email'] == cleanEmail)) {
      throw const TafuApiException('Ese correo ya está registrado.', status: 409);
    }
    if (restaurants.any((r) => r['slug'] == cleanSlug)) {
      throw const TafuApiException('Ese enlace ya está en uso. Prueba con otro.', status: 409);
    }

    final restaurantId = generateHexId(8);
    final restaurant = RestaurantData(
      id: restaurantId,
      slug: cleanSlug,
      name: cleanName,
    );

    accounts.add({
      'email': cleanEmail,
      'password': base64Encode(utf8.encode(password)),
      'restaurantId': restaurantId,
    });
    restaurants.add(restaurant.toJson());
    db['accounts'] = accounts;
    db['restaurants'] = restaurants;
    await _saveLocalDb(db);
    await _setSessionRestaurantId(restaurantId);
  }

  Future<void> loginRestaurant({
    required String email,
    required String password,
  }) async {
    if (await _hasRemoteApi()) {
      await _remoteRequest(
        '/restaurante/sesion',
        method: 'POST',
        data: {'email': email, 'password': password},
      );
      return;
    }
    final cleanEmail = sanitizeField(email, 160).toLowerCase();
    final db = await _readLocalDb();
    final accounts =
        (db['accounts'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final encoded = base64Encode(utf8.encode(password));
    final account = accounts
        .where((a) => a['email'] == cleanEmail && a['password'] == encoded)
        .firstOrNull;
    if (account == null) {
      throw const TafuApiException('Correo o contraseña incorrectos.', status: 401);
    }
    await _setSessionRestaurantId(account['restaurantId'].toString());
  }

  Future<void> logoutRestaurant() async {
    if (await _hasRemoteApi()) {
      await _remoteRequest('/restaurante/sesion', method: 'DELETE');
      return;
    }
    await _setSessionRestaurantId(null);
  }

  Future<PanelData> loadPanel() async {
    if (await _hasRemoteApi()) {
      final map = Map<String, dynamic>.from(await _remoteRequest('/restaurante/panel') as Map);
      return PanelData(
        restaurant: RestaurantData.fromJson(
          Map<String, dynamic>.from(map['restaurant'] as Map),
        ),
        orders: ((map['orders'] as List?) ?? const [])
            .map((e) => OrderRecord.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        contacts: ((map['contacts'] as List?) ?? const [])
            .map((e) => ContactRecord.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        links: ((map['links'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
    }

    final db = await _readLocalDb();
    final rawRestaurant = await _requireLocalRestaurant(db);
    final restaurant = RestaurantData.fromJson(rawRestaurant);
    final orders = (db['orders'] as List)
        .map((e) => OrderRecord.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((o) => o.restaurantId == restaurant.id)
        .toList();

    // Aggregate contacts from confirmed delivery orders
    final byPhone = <String, ContactRecord>{};
    for (final order in orders) {
      if (order.mode != 'domicilio' ||
          order.phone.isEmpty ||
          order.status == 'pendiente' ||
          order.status == 'cancelado') {
        continue;
      }
      final prev = byPhone[order.phone];
      if (prev == null) {
        byPhone[order.phone] = ContactRecord(
          name: order.name,
          phone: order.phone,
          orders: 1,
          lastOrder: order.createdAt,
        );
      } else {
        final newer = order.createdAt.compareTo(prev.lastOrder) > 0;
        byPhone[order.phone] = ContactRecord(
          name: newer ? order.name : prev.name,
          phone: prev.phone,
          orders: prev.orders + 1,
          lastOrder: newer ? order.createdAt : prev.lastOrder,
        );
      }
    }
    final contacts = byPhone.values.toList()
      ..sort((a, b) => b.lastOrder.compareTo(a.lastOrder));

    final origin = currentOrigin();
    return PanelData(
      restaurant: restaurant,
      orders: orders,
      contacts: contacts,
      links: origin.isNotEmpty ? [origin] : const [],
    );
  }

  // ---- Categories ----

  Future<void> saveCategory({String? id, required String name}) async {
    if (await _hasRemoteApi()) {
      await _remoteRequest(
        id != null ? '/restaurante/categorias/$id' : '/restaurante/categorias',
        method: id != null ? 'PUT' : 'POST',
        data: {'name': name},
      );
      return;
    }
    final cleanName = sanitizeField(name, 45);
    if (cleanName.isEmpty) throw const TafuApiException('Escribe el nombre de la categoría.');
    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final categories =
        ((raw['categories'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

    if (id != null && id.isNotEmpty) {
      final idx = categories.indexWhere((c) => c['id'] == id);
      if (idx == -1) throw const TafuApiException('Categoría no encontrada.', status: 404);
      categories[idx] = {'id': id, 'name': cleanName};
    } else {
      categories.add({'id': generateHexId(4), 'name': cleanName});
    }
    raw['categories'] = categories;
    await _saveLocalDb(db);
  }

  Future<void> moveCategory(String id, String direction) async {
    if (await _hasRemoteApi()) {
      await _remoteRequest(
        '/restaurante/categorias/$id/mover',
        method: 'PATCH',
        data: {'direction': direction},
      );
      return;
    }
    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final categories =
        ((raw['categories'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final index = categories.indexWhere((c) => c['id'] == id);
    if (index == -1) return;
    final target = direction == 'up' ? index - 1 : index + 1;
    if (target < 0 || target >= categories.length) return;
    final item = categories.removeAt(index);
    categories.insert(target, item);
    raw['categories'] = categories;
    await _saveLocalDb(db);
  }

  // ---- Photos ----

  Future<String> uploadPhoto({
    required Uint8List bytes,
    required String mimeType,
    required String type,
  }) async {
    if (bytes.length > 12 * 1024 * 1024) {
      throw const TafuApiException('La foto debe pesar hasta 12 MB.');
    }
    if (await _hasRemoteApi()) {
      final res = await _remoteRequest(
        '/restaurante/fotos?tipo=$type&recorte=0',
        method: 'POST',
        bytes: bytes,
        contentType: mimeType,
      ) as Map;
      return (res['image'] ?? '').toString();
    }
    return _prepareLocalPhoto(bytes, mimeType);
  }

  Future<String> _prepareLocalPhoto(Uint8List bytes, String mimeType) async {
    const maxStoredBytes = 240 * 1024;
    try {
      int? width;
      int? height;
      for (final size in [720, 480, 320]) {
        final ui.Codec codec;
        if (width == null || height == null) {
          final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
          codec = await ui.instantiateImageCodecWithSize(
            buffer,
            getTargetSize: (originalWidth, originalHeight) {
              width = originalWidth;
              height = originalHeight;
              if (originalWidth * originalHeight > 40000000) {
                throw const TafuApiException('Usa una foto de menos de 40 megapíxeles.');
              }
              return originalWidth >= originalHeight
                  ? ui.TargetImageSize(width: originalWidth < size ? originalWidth : size)
                  : ui.TargetImageSize(height: originalHeight < size ? originalHeight : size);
            },
          );
        } else {
          final landscape = width! >= height!;
          codec = await ui.instantiateImageCodec(
            bytes,
            targetWidth: landscape ? size : null,
            targetHeight: landscape ? null : size,
            allowUpscaling: false,
          );
        }
        try {
          if (codec.frameCount != 1) {
            throw const TafuApiException('Elige una foto sin animación.');
          }
          final frame = await codec.getNextFrame();
          try {
            if (width! <= 1050 && height! <= 1050 && bytes.length <= maxStoredBytes) {
              return 'data:$mimeType;base64,${base64Encode(bytes)}';
            }
            final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
            if (png != null && png.lengthInBytes <= maxStoredBytes) {
              final data = png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
              return 'data:image/png;base64,${base64Encode(data)}';
            }
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    } on TafuApiException {
      rethrow;
    } catch (_) {
      throw const TafuApiException('No se pudo leer la imagen. Prueba con JPG, PNG o WebP.');
    }
    throw const TafuApiException('Usa una foto más pequeña para guardarla en este navegador.');
  }

  // ---- Products ----

  Future<void> saveDish({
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
  }) async {
    if (await _hasRemoteApi()) {
      await _remoteRequest(
        id != null ? '/restaurante/productos/$id' : '/restaurante/productos',
        method: id != null ? 'PUT' : 'POST',
        data: {
          'name': name,
          'description': description,
          'category': category,
          'price': price,
          'sku': sku,
          'taxType': taxType,
          'taxRate': taxRate,
          'variantes': variantes.map((v) => v.toJson()).toList(),
          'image': image,
          'available': available,
        },
      );
      return;
    }

    final cleanName = sanitizeField(name, 75);
    if (cleanName.isEmpty) throw const TafuApiException('Escribe el nombre del producto.');
    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final dishes =
        ((raw['dishes'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

    final dishId = (id != null && id.isNotEmpty) ? id : generateHexId(5);
    final cleanVariantes = <Map<String, dynamic>>[];
    for (var i = 0; i < variantes.length; i++) {
      final v = variantes[i];
      final vName = sanitizeField(v.nombre, 45);
      if (vName.isEmpty || v.precio < 1) {
        throw const TafuApiException('Completa el nombre y precio de cada variante.');
      }
      final vId = v.id.isNotEmpty ? v.id : generateHexId(4);
      final vSku = sanitizeField(v.sku, 32).isNotEmpty
          ? sanitizeField(v.sku, 32)
          : '${dishId.toUpperCase()}-V${i + 1}';
      cleanVariantes.add({
        'id': vId,
        'nombre': vName,
        'sku': vSku,
        'precio': v.precio,
      });
    }

    final effectivePrice = cleanVariantes.isNotEmpty
        ? cleanVariantes.map((v) => v['precio'] as int).reduce((a, b) => a < b ? a : b)
        : price;
    if (effectivePrice < 1 || effectivePrice > 10000000) {
      throw const TafuApiException('Escribe un precio válido en COP.');
    }

    final cleanDish = {
      'id': dishId,
      'name': cleanName,
      'description': sanitizeField(description, 350),
      'category': category,
      'price': effectivePrice,
      'sku': sanitizeField(sku, 32).isNotEmpty ? sanitizeField(sku, 32) : dishId.toUpperCase(),
      'taxType': ['IVA', 'INC'].contains(taxType) ? taxType : 'ninguno',
      'taxRate': taxType == 'ninguno' ? 0 : taxRate.clamp(0, 10000),
      'variantes': cleanVariantes,
      'image': image,
      'available': available,
    };

    final idx = dishes.indexWhere((d) => d['id'] == dishId);
    if (idx >= 0) {
      dishes[idx] = cleanDish;
    } else {
      dishes.add(cleanDish);
    }
    raw['dishes'] = dishes;
    await _saveLocalDb(db);
  }

  // ---- Orders CRM ----

  Future<void> updateOrderStatus(String orderId, String status) async {
    if (await _hasRemoteApi()) {
      await _remoteRequest(
        '/restaurante/pedidos/$orderId',
        method: 'PATCH',
        data: {'status': status},
      );
      return;
    }
    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final orders = (db['orders'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final idx = orders.indexWhere((o) => o['id'] == orderId && o['restaurantId'] == raw['id']);
    if (idx == -1) throw const TafuApiException('Pedido no encontrado.', status: 404);
    orders[idx]['status'] = status;
    db['orders'] = orders;
    await _saveLocalDb(db);
  }

  // ---- Profile ----

  Future<RestaurantData> saveProfile({
    required String name,
    required String location,
    required String city,
    required String hours,
    required String description,
    required String image,
    required String whatsapp,
    required bool delivery,
    required bool published,
  }) async {
    if (await _hasRemoteApi()) {
      final res = await _remoteRequest(
        '/restaurante/perfil',
        method: 'PUT',
        data: {
          'name': name,
          'location': location,
          'city': city,
          'hours': hours,
          'description': description,
          'image': image,
          'whatsapp': whatsapp,
          'delivery': delivery,
          'published': published,
        },
      ) as Map;
      return RestaurantData.fromJson(Map<String, dynamic>.from(res));
    }
    final cleanName = sanitizeField(name, 80);
    if (cleanName.isEmpty) throw const TafuApiException('Escribe el nombre del local.');
    final cleanPhone = whatsapp.trim().isNotEmpty ? normalizePhone(whatsapp) : '';
    if (delivery && !isValidPhone(cleanPhone)) {
      throw const TafuApiException('Escribe un WhatsApp válido con indicativo para habilitar domicilios.');
    }

    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final dishes = ((raw['dishes'] as List?) ?? const []);
    final hasVisible = dishes.any((d) => (d as Map)['available'] != false);
    if (published && !hasVisible) {
      throw const TafuApiException('Agrega al menos un producto visible para publicar la carta.');
    }

    raw['name'] = cleanName;
    raw['location'] = sanitizeField(location, 100);
    raw['city'] = sanitizeField(city, 90);
    raw['hours'] = sanitizeField(hours, 220);
    raw['description'] = sanitizeField(description, 220);
    raw['image'] = image;
    raw['whatsapp'] = cleanPhone;
    raw['delivery'] = delivery;
    raw['published'] = published;
    await _saveLocalDb(db);
    return RestaurantData.fromJson(raw);
  }

  // ---- POS ----

  Future<PosPanelData> loadPos() async {
    if (await _hasRemoteApi()) {
      final map = Map<String, dynamic>.from(await _remoteRequest('/restaurante/pos') as Map);
      return PosPanelData(
        active: map['active'] is Map
            ? CashShift.fromJson(Map<String, dynamic>.from(map['active'] as Map))
            : null,
        shifts: ((map['shifts'] as List?) ?? const [])
            .map((e) => CashShift.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        receipts: ((map['receipts'] as List?) ?? const [])
            .map((e) => ReceiptRecord.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        bridgeReady: map['bridgeReady'] == true,
      );
    }

    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final restId = raw['id'].toString();
    final receipts = (db['receipts'] as List)
        .map((e) => ReceiptRecord.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((r) => r.restaurantId == restId)
        .toList();
    final rawShifts = (db['shifts'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((s) => s['restaurantId'] == restId)
        .toList();

    final shifts = rawShifts.map((s) {
      final computed = _computeShiftBalance(s, receipts);
      return CashShift.fromJson({...s, ...computed});
    }).toList();

    return PosPanelData(
      active: shifts.where((s) => s.closedAt == null).firstOrNull,
      shifts: shifts,
      receipts: receipts,
      bridgeReady: false,
    );
  }

  Map<String, dynamic> _computeShiftBalance(
    Map<String, dynamic> shift,
    List<ReceiptRecord> receipts,
  ) {
    final payments = <String, int>{for (final k in paymentLabels.keys) k: 0};
    var sales = 0;
    var gross = 0;
    for (final r in receipts) {
      if (r.shiftId != shift['id']) continue;
      if (payments.containsKey(r.payment)) {
        payments[r.payment] = payments[r.payment]! + r.total;
      }
      sales++;
      gross += r.total;
    }
    final opening = (shift['opening'] as num?)?.round() ?? 0;
    return {
      'payments': payments,
      'sales': sales,
      'gross': gross,
      'expected': opening + (payments['efectivo'] ?? 0),
    };
  }

  Future<void> openCashShift({required String cashier, required int opening}) async {
    if (await _hasRemoteApi()) {
      await _remoteRequest(
        '/restaurante/pos/caja',
        method: 'POST',
        data: {'cashier': cashier, 'opening': opening},
      );
      return;
    }
    final cleanCashier = sanitizeField(cashier, 60);
    if (cleanCashier.isEmpty) throw const TafuApiException('Escribe el nombre de quien abre caja.');
    if (opening < 0) throw const TafuApiException('Ingresa un valor de caja válido en pesos enteros.');

    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final shifts = (db['shifts'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    if (shifts.any((s) => s['restaurantId'] == raw['id'] && s['closedAt'] == null)) {
      throw const TafuApiException('Ya hay una caja abierta.', status: 409);
    }
    shifts.insert(0, {
      'id': generateHexId(8),
      'restaurantId': raw['id'],
      'cashier': cleanCashier,
      'opening': opening,
      'openedAt': DateTime.now().toUtc().toIso8601String(),
    });
    db['shifts'] = shifts;
    await _saveLocalDb(db);
  }

  Future<void> closeCashShift({required String shiftId, required int counted}) async {
    if (await _hasRemoteApi()) {
      await _remoteRequest(
        '/restaurante/pos/caja/$shiftId',
        method: 'PATCH',
        data: {'counted': counted},
      );
      return;
    }
    if (counted < 0) throw const TafuApiException('Ingresa un valor contado válido.');
    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final shifts = (db['shifts'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final idx = shifts.indexWhere(
      (s) => s['id'] == shiftId && s['restaurantId'] == raw['id'] && s['closedAt'] == null,
    );
    if (idx == -1) throw const TafuApiException('Esa caja ya está cerrada o no existe.', status: 409);
    final receipts = (db['receipts'] as List)
        .map((e) => ReceiptRecord.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((r) => r.restaurantId == raw['id'])
        .toList();
    final totals = _computeShiftBalance(shifts[idx], receipts);
    final expected = totals['expected'] as int;
    shifts[idx] = {
      ...shifts[idx],
      ...totals,
      'counted': counted,
      'difference': counted - expected,
      'closedAt': DateTime.now().toUtc().toIso8601String(),
    };
    db['shifts'] = shifts;
    await _saveLocalDb(db);
  }

  Future<ReceiptRecord> recordPosSale({
    required String shiftId,
    required String orderId,
    required String payment,
    required List<Map<String, dynamic>> items,
    int? cashReceived,
    required String buyerName,
    required String buyerIdType,
    required String buyerId,
    required String buyerEmail,
    required String requestId,
  }) async {
    if (await _hasRemoteApi()) {
      final res = await _remoteRequest(
        '/restaurante/pos/ventas',
        method: 'POST',
        data: {
          'shiftId': shiftId,
          'orderId': orderId,
          'payment': payment,
          'items': items,
          if (cashReceived != null) 'cashReceived': cashReceived,
          'buyerName': buyerName,
          'buyerIdType': buyerIdType,
          'buyerId': buyerId,
          'buyerEmail': buyerEmail,
          'requestId': requestId,
        },
      ) as Map;
      return ReceiptRecord.fromJson(Map<String, dynamic>.from(res));
    }

    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final restaurant = RestaurantData.fromJson(raw);
    final receipts =
        (db['receipts'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final existing = receipts
        .where((r) => r['restaurantId'] == restaurant.id && r['requestId'] == requestId)
        .firstOrNull;
    if (existing != null) return ReceiptRecord.fromJson(existing);

    final shifts = (db['shifts'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final shift = shifts
        .where((s) => s['id'] == shiftId && s['restaurantId'] == restaurant.id && s['closedAt'] == null)
        .firstOrNull;
    if (shift == null) {
      throw const TafuApiException('Abre la caja para registrar el cobro.', status: 409);
    }
    if (!paymentLabels.containsKey(payment)) {
      throw const TafuApiException('Selecciona el medio de pago.');
    }

    final orders = (db['orders'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    Map<String, dynamic> orderMap;
    List<OrderLineItem> resolvedItems;
    bool isExistingOrder = false;

    if (orderId.isNotEmpty) {
      final found = orders
          .where((o) => o['id'] == orderId && o['restaurantId'] == restaurant.id)
          .firstOrNull;
      if (found == null) throw const TafuApiException('Pedido no encontrado.', status: 404);
      if ((found['receiptNumber'] ?? '').toString().isNotEmpty ||
          ['pendiente', 'cancelado'].contains(found['status'])) {
        throw const TafuApiException('El pedido tiene un cobro o no está confirmado.', status: 409);
      }
      orderMap = found;
      resolvedItems = ((found['items'] as List?) ?? const [])
          .map((e) => OrderLineItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      isExistingOrder = true;
    } else {
      resolvedItems = _resolveOrderLines(restaurant, items);
      final total = resolvedItems.fold<int>(0, (s, l) => s + l.price * l.quantity);
      orderMap = {
        'id': generateHexId(5, upper: true),
        'restaurantId': restaurant.id,
        'mode': 'mostrador',
        'status': 'entregado',
        'name': '',
        'phone': '',
        'table': '',
        'items': resolvedItems.map((e) => e.toJson()).toList(),
        'total': total,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
    }

    final billing = restaurant.billing;
    final issuer = {
      ...billing.toJson(),
      'tradeName': restaurant.name,
    };
    var maxSeq = 0;
    for (final r in receipts) {
      if (r['restaurantId'] == restaurant.id &&
          (r['issuer'] as Map?)?['prefix'] == billing.prefix) {
        final seq = (r['sequence'] as num?)?.round() ?? 0;
        if (seq > maxSeq) maxSeq = seq;
      }
    }
    final sequence = maxSeq + 1 > billing.start ? maxSeq + 1 : billing.start;
    final number = '${billing.prefix}-${sequence.toString().padLeft(6, '0')}';

    final summary = computeTaxSummary(resolvedItems);
    final received = cashReceived ?? summary.total;
    if (payment == 'efectivo' && received < summary.total) {
      throw const TafuApiException('El efectivo recibido debe cubrir el total de la venta.');
    }

    final cleanBuyerName = sanitizeField(buyerName, 100).isNotEmpty
        ? sanitizeField(buyerName, 100)
        : ((orderMap['name'] ?? '').toString().isNotEmpty
            ? orderMap['name'].toString()
            : 'Consumidor final');
    final cleanBuyerId = sanitizeField(buyerId, 24);
    final cleanBuyerEmail = sanitizeField(buyerEmail, 160);
    if (buyerIdType.isNotEmpty &&
        (cleanBuyerId.isEmpty || cleanBuyerName == 'Consumidor final')) {
      throw const TafuApiException('Completa el nombre, tipo y número de documento del comprador.');
    }
    if (cleanBuyerEmail.isNotEmpty && !isValidEmail(cleanBuyerEmail)) {
      throw const TafuApiException('Escribe un correo válido para el comprador.');
    }

    final receipt = ReceiptRecord(
      id: generateHexId(10),
      restaurantId: restaurant.id,
      shiftId: shift['id'].toString(),
      orderId: orderMap['id'].toString(),
      number: number,
      sequence: sequence,
      payment: payment,
      cashier: shift['cashier'].toString(),
      issuedAt: DateTime.now().toUtc().toIso8601String(),
      issuer: issuer,
      buyer: {
        'name': cleanBuyerName,
        'id': cleanBuyerId,
        'email': cleanBuyerEmail,
        if (buyerIdType.isNotEmpty) 'idType': buyerIdType,
      },
      items: resolvedItems,
      base: summary.base,
      taxes: summary.taxes,
      total: summary.total,
      channel: orderMap['mode'].toString(),
      table: (orderMap['table'] ?? '').toString(),
      logo: billing.showLogo ? restaurant.image : '',
      cashReceived: payment == 'efectivo' ? received : null,
      change: payment == 'efectivo' ? received - summary.total : null,
    );

    final receiptMap = {
      ...receipt.toJson(),
      'requestId': requestId,
    };
    receipts.insert(0, receiptMap);

    final updatedOrder = {
      ...orderMap,
      'receiptId': receipt.id,
      'receiptNumber': number,
    };
    if (isExistingOrder) {
      final idx = orders.indexWhere((o) => o['id'] == orderMap['id']);
      if (idx >= 0) orders[idx] = updatedOrder;
    } else {
      orders.insert(0, updatedOrder);
    }

    db['receipts'] = receipts;
    db['orders'] = orders;
    await _saveLocalDb(db);
    return receipt;
  }

  Future<ReceiptRecord> registerFiscalDocument({
    required String receiptId,
    required String type,
    required String action,
    String number = '',
    String code = '',
  }) async {
    if (await _hasRemoteApi()) {
      final res = await _remoteRequest(
        '/restaurante/pos/ventas/$receiptId/electronico',
        method: 'POST',
        data: {
          'type': type,
          'action': action,
          if (number.isNotEmpty) 'number': number,
          if (code.isNotEmpty) 'code': code,
        },
      ) as Map;
      return ReceiptRecord.fromJson(Map<String, dynamic>.from(res));
    }

    final cleanNumber = sanitizeField(number, 45);
    final cleanCode = sanitizeField(code, 96);
    if (action != 'registrar') {
      throw const TafuApiException('Conecta un proveedor habilitado para emitir desde Tafu.');
    }
    if (cleanNumber.isEmpty || !RegExp(r'^[0-9a-fA-F]{96}$').hasMatch(cleanCode)) {
      throw const TafuApiException('Escribe el número oficial y el código CUFE/CUDE de 96 caracteres hexadecimales.');
    }

    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    final receipts =
        (db['receipts'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final idx =
        receipts.indexWhere((r) => r['id'] == receiptId && r['restaurantId'] == raw['id']);
    if (idx == -1) throw const TafuApiException('Comprobante no encontrado.', status: 404);

    final fiscal = FiscalInfo(
      type: type,
      status: 'registrado',
      number: cleanNumber,
      code: cleanCode,
    );
    receipts[idx]['fiscal'] = fiscal.toJson();

    final orders = (db['orders'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final orderId = receipts[idx]['orderId'];
    for (var i = 0; i < orders.length; i++) {
      if (orders[i]['id'] == orderId) {
        orders[i]['fiscalNumber'] = cleanNumber;
        orders[i]['fiscalStatus'] = 'registrado';
      }
    }
    db['receipts'] = receipts;
    db['orders'] = orders;
    await _saveLocalDb(db);
    return ReceiptRecord.fromJson(receipts[idx]);
  }

  Future<BillingConfig> saveBillingConfig(BillingConfig config) async {
    if (await _hasRemoteApi()) {
      final res = await _remoteRequest(
        '/restaurante/pos/configuracion',
        method: 'PUT',
        data: config.toJson(),
      ) as Map;
      return BillingConfig.fromJson(
        res['billing'] is Map ? Map<String, dynamic>.from(res['billing'] as Map) : null,
      );
    }
    final prefix = sanitizeField(config.prefix, 10).toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{1,10}$').hasMatch(prefix) ||
        config.start < 1 ||
        config.start > 999999999) {
      throw const TafuApiException(
        'El prefijo POS admite letras y números. Escribe un inicio de 1 a 999999999.',
      );
    }
    final taxId = sanitizeField(config.taxId, 24).replaceAll(RegExp(r'\s+'), '');
    if (taxId.isNotEmpty && !RegExp(r'^[0-9]{4,22}(?:-[0-9])?$').hasMatch(taxId)) {
      throw const TafuApiException(
        'Escribe el NIT en dígitos y separa el dígito de verificación con un guion si lo tienes.',
      );
    }
    final email = sanitizeField(config.email, 160);
    if (email.isNotEmpty && !isValidEmail(email)) {
      throw const TafuApiException('Escribe un correo de facturación válido.');
    }

    final cleaned = BillingConfig(
      legalName: sanitizeField(config.legalName, 100),
      taxId: taxId,
      address: sanitizeField(config.address, 120),
      city: sanitizeField(config.city, 90),
      phone: sanitizeField(config.phone, 24),
      email: email,
      branch: sanitizeField(config.branch, 80),
      responsibilities: sanitizeField(config.responsibilities, 160),
      cashier: sanitizeField(config.cashier, 60),
      prefix: prefix,
      start: config.start,
      footer: sanitizeField(config.footer, 140),
      paper: config.paper == '58' ? '58' : '80',
      showSku: config.showSku,
      showLogo: config.showLogo,
    );

    final db = await _readLocalDb();
    final raw = await _requireLocalRestaurant(db);
    raw['billing'] = cleaned.toJson();
    await _saveLocalDb(db);
    return cleaned;
  }

  // ---- Cart Persistence ----

  Future<bool> hasOpenedMenu(String slug) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('tafu-menu-opened-$slug') ?? false;
  }

  Future<void> rememberOpenedMenu(String slug) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tafu-menu-opened-$slug', true);
  }

  Future<Map<String, int>> loadCart(String slug) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('tafu-cart-$slug');
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map;
      final out = <String, int>{};
      for (final entry in decoded.entries) {
        final v = (entry.value as num?)?.round() ?? 0;
        if (v > 0 && v <= 20) out[entry.key.toString()] = v;
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveCart(String slug, Map<String, int> cart) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tafu-cart-$slug', jsonEncode(cart));
  }
}
