// Domain models and business rules ported from dominio/productos.mjs and dominio/pos.mjs

const Map<String, String> paymentLabels = {
  'efectivo': 'Efectivo',
  'tarjeta': 'Tarjeta',
  'transferencia': 'Transferencia',
};

const Map<String, String> buyerIdLabels = {
  'CC': 'Cédula de ciudadanía',
  'NIT': 'NIT',
  'CE': 'Cédula de extranjería',
  'PA': 'Pasaporte',
  'TI': 'Tarjeta de identidad',
  'RC': 'Registro civil',
  'PPT': 'Permiso por protección temporal',
  'OTRO': 'Otro documento',
};

const Map<String, String> orderStatusLabels = {
  'pendiente': 'Pendiente de WhatsApp',
  'recibido': 'Recibido',
  'preparando': 'Preparando',
  'listo': 'Listo',
  'entregado': 'Entregado',
  'cancelado': 'Cancelado',
};

const Map<String, (String, String)> nextOrderStatus = {
  'pendiente': ('recibido', 'Confirmar desde el chat'),
  'recibido': ('preparando', 'Empezar preparación'),
  'preparando': ('listo', 'Marcar listo'),
  'listo': ('entregado', 'Marcar entregado'),
};

const Map<String, String> fiscalLabels = {
  'factura_electronica': 'Factura electrónica de venta',
  'pos_electronico': 'Tiquete POS electrónico',
};

const Map<String, String> fiscalStatusLabels = {
  'registrado': 'Vinculado por el restaurante',
  'validado': 'Validado según el proveedor',
  'pendiente': 'Pendiente de validación',
  'rechazado': 'Rechazado por el proveedor',
};

const Map<String, String> channelLabels = {
  'mesa': 'Mesa',
  'domicilio': 'Domicilio',
  'mostrador': 'Mostrador',
};

const List<String> requiredIssuerFields = ['legalName', 'taxId', 'address', 'city'];

String productKey(String productId, [String variantId = '']) =>
    variantId.isNotEmpty ? '$productId:$variantId' : productId;

String productLabel(String name, [String? variantName]) =>
    (variantName != null && variantName.isNotEmpty) ? '$name · $variantName' : name;

class DishVariant {
  final String id;
  final String nombre;
  final String sku;
  final int precio;

  const DishVariant({
    required this.id,
    required this.nombre,
    required this.sku,
    required this.precio,
  });

  factory DishVariant.fromJson(Map<String, dynamic> json) => DishVariant(
        id: (json['id'] ?? '').toString(),
        nombre: (json['nombre'] ?? '').toString(),
        sku: (json['sku'] ?? '').toString(),
        precio: (json['precio'] as num?)?.round() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'sku': sku,
        'precio': precio,
      };

  DishVariant copyWith({String? id, String? nombre, String? sku, int? precio}) =>
      DishVariant(
        id: id ?? this.id,
        nombre: nombre ?? this.nombre,
        sku: sku ?? this.sku,
        precio: precio ?? this.precio,
      );
}

class CategoryItem {
  final String id;
  final String name;

  const CategoryItem({required this.id, required this.name});

  factory CategoryItem.fromJson(Map<String, dynamic> json) => CategoryItem(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

class Dish {
  final String id;
  final String name;
  final String description;
  final String category;
  final int price;
  final String sku;
  final String taxType;
  final int taxRate; // basis points: 1900 = 19%, 800 = 8%
  final List<DishVariant> variantes;
  final String image;
  final bool available;

  const Dish({
    required this.id,
    required this.name,
    this.description = '',
    required this.category,
    required this.price,
    this.sku = '',
    this.taxType = 'ninguno',
    this.taxRate = 0,
    this.variantes = const [],
    this.image = '',
    this.available = true,
  });

  List<DishVariant> get opciones {
    if (variantes.isNotEmpty) return variantes;
    return [
      DishVariant(
        id: '',
        nombre: '',
        sku: sku.isNotEmpty ? sku : id.toUpperCase(),
        precio: price,
      ),
    ];
  }

  int get precioDesde => opciones.map((o) => o.precio).reduce((a, b) => a < b ? a : b);

  factory Dish.fromJson(Map<String, dynamic> json) => Dish(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        category: (json['category'] ?? '').toString(),
        price: (json['price'] as num?)?.round() ?? 0,
        sku: (json['sku'] ?? '').toString(),
        taxType: (json['taxType'] ?? 'ninguno').toString(),
        taxRate: (json['taxRate'] as num?)?.round() ?? 0,
        variantes: ((json['variantes'] as List?) ?? const [])
            .map((v) => DishVariant.fromJson(Map<String, dynamic>.from(v as Map)))
            .toList(),
        image: (json['image'] ?? '').toString(),
        available: json['available'] != false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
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
      };
}

class BillingConfig {
  final String legalName;
  final String taxId;
  final String address;
  final String city;
  final String phone;
  final String email;
  final String branch;
  final String responsibilities;
  final String cashier;
  final String prefix;
  final int start;
  final String footer;
  final String paper;
  final bool showSku;
  final bool showLogo;

  const BillingConfig({
    this.legalName = '',
    this.taxId = '',
    this.address = '',
    this.city = '',
    this.phone = '',
    this.email = '',
    this.branch = '',
    this.responsibilities = '',
    this.cashier = '',
    this.prefix = 'POS',
    this.start = 1,
    this.footer = '',
    this.paper = '80',
    this.showSku = true,
    this.showLogo = false,
  });

  bool get isIssuerComplete =>
      legalName.trim().isNotEmpty &&
      taxId.trim().isNotEmpty &&
      address.trim().isNotEmpty &&
      city.trim().isNotEmpty;

  factory BillingConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const BillingConfig();
    return BillingConfig(
      legalName: (json['legalName'] ?? '').toString(),
      taxId: (json['taxId'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      branch: (json['branch'] ?? '').toString(),
      responsibilities: (json['responsibilities'] ?? '').toString(),
      cashier: (json['cashier'] ?? '').toString(),
      prefix: (json['prefix'] ?? 'POS').toString().isEmpty ? 'POS' : (json['prefix'] ?? 'POS').toString(),
      start: (json['start'] as num?)?.round() ?? 1,
      footer: (json['footer'] ?? '').toString(),
      paper: json['paper'] == '58' ? '58' : '80',
      showSku: json['showSku'] != false,
      showLogo: json['showLogo'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'legalName': legalName,
        'taxId': taxId,
        'address': address,
        'city': city,
        'phone': phone,
        'email': email,
        'branch': branch,
        'responsibilities': responsibilities,
        'cashier': cashier,
        'prefix': prefix,
        'start': start,
        'footer': footer,
        'paper': paper,
        'showSku': showSku,
        'showLogo': showLogo,
      };

  BillingConfig copyWith({
    String? legalName,
    String? taxId,
    String? address,
    String? city,
    String? phone,
    String? email,
    String? branch,
    String? responsibilities,
    String? cashier,
    String? prefix,
    int? start,
    String? footer,
    String? paper,
    bool? showSku,
    bool? showLogo,
  }) =>
      BillingConfig(
        legalName: legalName ?? this.legalName,
        taxId: taxId ?? this.taxId,
        address: address ?? this.address,
        city: city ?? this.city,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        branch: branch ?? this.branch,
        responsibilities: responsibilities ?? this.responsibilities,
        cashier: cashier ?? this.cashier,
        prefix: prefix ?? this.prefix,
        start: start ?? this.start,
        footer: footer ?? this.footer,
        paper: paper ?? this.paper,
        showSku: showSku ?? this.showSku,
        showLogo: showLogo ?? this.showLogo,
      );
}

class DirectoryEntry {
  final String slug;
  final String name;
  final String location;
  final String city;
  final String description;
  final String image;

  const DirectoryEntry({
    required this.slug,
    required this.name,
    this.location = '',
    this.city = '',
    this.description = '',
    this.image = '',
  });

  factory DirectoryEntry.fromJson(Map<String, dynamic> json) => DirectoryEntry(
        slug: (json['slug'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        location: (json['location'] ?? '').toString(),
        city: (json['city'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        image: (json['image'] ?? '').toString(),
      );
}

class RestaurantData {
  final String id;
  final String slug;
  final String name;
  final String location;
  final String city;
  final String hours;
  final String description;
  final String image;
  final String whatsapp;
  final bool delivery;
  final bool published;
  final List<CategoryItem> categories;
  final List<Dish> dishes;
  final BillingConfig billing;

  const RestaurantData({
    required this.id,
    required this.slug,
    required this.name,
    this.location = '',
    this.city = '',
    this.hours = '',
    this.description = '',
    this.image = '',
    this.whatsapp = '',
    this.delivery = false,
    this.published = false,
    this.categories = const [],
    this.dishes = const [],
    this.billing = const BillingConfig(),
  });

  factory RestaurantData.fromJson(Map<String, dynamic> json) => RestaurantData(
        id: (json['id'] ?? '').toString(),
        slug: (json['slug'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        location: (json['location'] ?? '').toString(),
        city: (json['city'] ?? '').toString(),
        hours: (json['hours'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        image: (json['image'] ?? '').toString(),
        whatsapp: (json['whatsapp'] ?? '').toString(),
        delivery: json['delivery'] == true,
        published: json['published'] == true,
        categories: ((json['categories'] as List?) ?? const [])
            .map((c) => CategoryItem.fromJson(Map<String, dynamic>.from(c as Map)))
            .toList(),
        dishes: ((json['dishes'] as List?) ?? const [])
            .map((d) => Dish.fromJson(Map<String, dynamic>.from(d as Map)))
            .toList(),
        billing: BillingConfig.fromJson(
          json['billing'] is Map ? Map<String, dynamic>.from(json['billing'] as Map) : null,
        ),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'slug': slug,
        'name': name,
        'location': location,
        'city': city,
        'hours': hours,
        'description': description,
        'image': image,
        'whatsapp': whatsapp,
        'delivery': delivery,
        'published': published,
        'categories': categories.map((c) => c.toJson()).toList(),
        'dishes': dishes.map((d) => d.toJson()).toList(),
        'billing': billing.toJson(),
      };
}

class OrderLineItem {
  final String id;
  final String variantId;
  final String name;
  final String variantName;
  final String sku;
  final String productSku;
  final int price;
  final int quantity;
  final String taxType;
  final int taxRate;

  const OrderLineItem({
    required this.id,
    this.variantId = '',
    required this.name,
    this.variantName = '',
    this.sku = '',
    this.productSku = '',
    required this.price,
    required this.quantity,
    this.taxType = 'ninguno',
    this.taxRate = 0,
  });

  factory OrderLineItem.fromJson(Map<String, dynamic> json) => OrderLineItem(
        id: (json['id'] ?? '').toString(),
        variantId: (json['variantId'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        variantName: (json['variantName'] ?? '').toString(),
        sku: (json['sku'] ?? '').toString(),
        productSku: (json['productSku'] ?? '').toString(),
        price: (json['price'] as num?)?.round() ?? 0,
        quantity: (json['quantity'] as num?)?.round() ?? 1,
        taxType: (json['taxType'] ?? 'ninguno').toString(),
        taxRate: (json['taxRate'] as num?)?.round() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'variantId': variantId,
        'name': name,
        'variantName': variantName,
        'sku': sku,
        'productSku': productSku,
        'price': price,
        'quantity': quantity,
        'taxType': taxType,
        'taxRate': taxRate,
      };
}

class OrderRecord {
  final String id;
  final String requestId;
  final String restaurantId;
  final String mode;
  final String name;
  final String table;
  final String phone;
  final String address;
  final String neighborhood;
  final String notes;
  final List<OrderLineItem> items;
  final int total;
  final String status;
  final String createdAt;
  final String whatsappUrl;
  final String receiptId;
  final String receiptNumber;
  final String fiscalNumber;
  final String fiscalStatus;

  const OrderRecord({
    required this.id,
    this.requestId = '',
    this.restaurantId = '',
    required this.mode,
    this.name = '',
    this.table = '',
    this.phone = '',
    this.address = '',
    this.neighborhood = '',
    this.notes = '',
    required this.items,
    required this.total,
    required this.status,
    required this.createdAt,
    this.whatsappUrl = '',
    this.receiptId = '',
    this.receiptNumber = '',
    this.fiscalNumber = '',
    this.fiscalStatus = '',
  });

  factory OrderRecord.fromJson(Map<String, dynamic> json) => OrderRecord(
        id: (json['id'] ?? '').toString(),
        requestId: (json['requestId'] ?? '').toString(),
        restaurantId: (json['restaurantId'] ?? '').toString(),
        mode: (json['mode'] ?? 'mesa').toString(),
        name: (json['name'] ?? '').toString(),
        table: (json['table'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
        neighborhood: (json['neighborhood'] ?? '').toString(),
        notes: (json['notes'] ?? '').toString(),
        items: ((json['items'] as List?) ?? const [])
            .map((e) => OrderLineItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        total: (json['total'] as num?)?.round() ?? 0,
        status: (json['status'] ?? 'recibido').toString(),
        createdAt: (json['createdAt'] ?? '').toString(),
        whatsappUrl: (json['whatsappUrl'] ?? '').toString(),
        receiptId: (json['receiptId'] ?? '').toString(),
        receiptNumber: (json['receiptNumber'] ?? '').toString(),
        fiscalNumber: (json['fiscalNumber'] ?? '').toString(),
        fiscalStatus: (json['fiscalStatus'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'requestId': requestId,
        'restaurantId': restaurantId,
        'mode': mode,
        'name': name,
        'table': table,
        'phone': phone,
        'address': address,
        'neighborhood': neighborhood,
        'notes': notes,
        'items': items.map((e) => e.toJson()).toList(),
        'total': total,
        'status': status,
        'createdAt': createdAt,
        if (whatsappUrl.isNotEmpty) 'whatsappUrl': whatsappUrl,
        if (receiptId.isNotEmpty) 'receiptId': receiptId,
        if (receiptNumber.isNotEmpty) 'receiptNumber': receiptNumber,
        if (fiscalNumber.isNotEmpty) 'fiscalNumber': fiscalNumber,
        if (fiscalStatus.isNotEmpty) 'fiscalStatus': fiscalStatus,
      };
}

class ContactRecord {
  final String name;
  final String phone;
  final int orders;
  final String lastOrder;

  const ContactRecord({
    required this.name,
    required this.phone,
    required this.orders,
    required this.lastOrder,
  });

  factory ContactRecord.fromJson(Map<String, dynamic> json) => ContactRecord(
        name: (json['name'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        orders: (json['orders'] as num?)?.round() ?? 0,
        lastOrder: (json['lastOrder'] ?? '').toString(),
      );
}

class TaxSummaryLine {
  final String type;
  final int rate;
  final int base;
  final int value;

  const TaxSummaryLine({
    required this.type,
    required this.rate,
    required this.base,
    required this.value,
  });

  factory TaxSummaryLine.fromJson(Map<String, dynamic> json) => TaxSummaryLine(
        type: (json['type'] ?? '').toString(),
        rate: (json['rate'] as num?)?.round() ?? 0,
        base: (json['base'] as num?)?.round() ?? 0,
        value: (json['value'] as num?)?.round() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'type': type,
        'rate': rate,
        'base': base,
        'value': value,
      };
}

class FiscalInfo {
  final String type;
  final String status;
  final String number;
  final String code;
  final String message;
  final String representationUrl;

  const FiscalInfo({
    required this.type,
    required this.status,
    this.number = '',
    this.code = '',
    this.message = '',
    this.representationUrl = '',
  });

  factory FiscalInfo.fromJson(Map<String, dynamic> json) => FiscalInfo(
        type: (json['type'] ?? 'factura_electronica').toString(),
        status: (json['status'] ?? 'registrado').toString(),
        number: (json['number'] ?? '').toString(),
        code: (json['code'] ?? '').toString(),
        message: (json['message'] ?? '').toString(),
        representationUrl: (json['representationUrl'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'type': type,
        'status': status,
        if (number.isNotEmpty) 'number': number,
        if (code.isNotEmpty) 'code': code,
        if (message.isNotEmpty) 'message': message,
        if (representationUrl.isNotEmpty) 'representationUrl': representationUrl,
      };
}

class ReceiptRecord {
  final String id;
  final String restaurantId;
  final String shiftId;
  final String orderId;
  final String number;
  final int sequence;
  final String payment;
  final String cashier;
  final String issuedAt;
  final Map<String, dynamic> issuer;
  final Map<String, dynamic> buyer;
  final List<OrderLineItem> items;
  final int base;
  final List<TaxSummaryLine> taxes;
  final int total;
  final String channel;
  final String table;
  final String logo;
  final int? cashReceived;
  final int? change;
  final FiscalInfo? fiscal;

  const ReceiptRecord({
    required this.id,
    this.restaurantId = '',
    this.shiftId = '',
    this.orderId = '',
    required this.number,
    this.sequence = 1,
    required this.payment,
    this.cashier = '',
    required this.issuedAt,
    required this.issuer,
    required this.buyer,
    required this.items,
    required this.base,
    required this.taxes,
    required this.total,
    this.channel = '',
    this.table = '',
    this.logo = '',
    this.cashReceived,
    this.change,
    this.fiscal,
  });

  factory ReceiptRecord.fromJson(Map<String, dynamic> json) => ReceiptRecord(
        id: (json['id'] ?? '').toString(),
        restaurantId: (json['restaurantId'] ?? '').toString(),
        shiftId: (json['shiftId'] ?? '').toString(),
        orderId: (json['orderId'] ?? '').toString(),
        number: (json['number'] ?? '').toString(),
        sequence: (json['sequence'] as num?)?.round() ?? 1,
        payment: (json['payment'] ?? 'efectivo').toString(),
        cashier: (json['cashier'] ?? '').toString(),
        issuedAt: (json['issuedAt'] ?? '').toString(),
        issuer: json['issuer'] is Map ? Map<String, dynamic>.from(json['issuer'] as Map) : {},
        buyer: json['buyer'] is Map ? Map<String, dynamic>.from(json['buyer'] as Map) : {},
        items: ((json['items'] as List?) ?? const [])
            .map((e) => OrderLineItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        base: (json['base'] as num?)?.round() ?? 0,
        taxes: ((json['taxes'] as List?) ?? const [])
            .map((e) => TaxSummaryLine.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        total: (json['total'] as num?)?.round() ?? 0,
        channel: (json['channel'] ?? '').toString(),
        table: (json['table'] ?? '').toString(),
        logo: (json['logo'] ?? '').toString(),
        cashReceived: (json['cashReceived'] as num?)?.round(),
        change: (json['change'] as num?)?.round(),
        fiscal: json['fiscal'] is Map
            ? FiscalInfo.fromJson(Map<String, dynamic>.from(json['fiscal'] as Map))
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'restaurantId': restaurantId,
        'shiftId': shiftId,
        'orderId': orderId,
        'number': number,
        'sequence': sequence,
        'payment': payment,
        'cashier': cashier,
        'issuedAt': issuedAt,
        'issuer': issuer,
        'buyer': buyer,
        'items': items.map((e) => e.toJson()).toList(),
        'base': base,
        'taxes': taxes.map((e) => e.toJson()).toList(),
        'total': total,
        'channel': channel,
        'table': table,
        if (logo.isNotEmpty) 'logo': logo,
        if (cashReceived != null) 'cashReceived': cashReceived,
        if (change != null) 'change': change,
        if (fiscal != null) 'fiscal': fiscal!.toJson(),
      };
}

class CashShift {
  final String id;
  final String restaurantId;
  final String cashier;
  final int opening;
  final String openedAt;
  final String? closedAt;
  final Map<String, int> payments;
  final int sales;
  final int gross;
  final int expected;
  final int? counted;
  final int? difference;

  const CashShift({
    required this.id,
    this.restaurantId = '',
    required this.cashier,
    required this.opening,
    required this.openedAt,
    this.closedAt,
    required this.payments,
    required this.sales,
    required this.gross,
    required this.expected,
    this.counted,
    this.difference,
  });

  factory CashShift.fromJson(Map<String, dynamic> json) {
    final rawPayments = json['payments'] is Map ? json['payments'] as Map : const {};
    final paymentsMap = <String, int>{
      for (final key in paymentLabels.keys) key: (rawPayments[key] as num?)?.round() ?? 0,
    };
    return CashShift(
      id: (json['id'] ?? '').toString(),
      restaurantId: (json['restaurantId'] ?? '').toString(),
      cashier: (json['cashier'] ?? '').toString(),
      opening: (json['opening'] as num?)?.round() ?? 0,
      openedAt: (json['openedAt'] ?? '').toString(),
      closedAt: json['closedAt']?.toString(),
      payments: paymentsMap,
      sales: (json['sales'] as num?)?.round() ?? 0,
      gross: (json['gross'] as num?)?.round() ?? 0,
      expected: (json['expected'] as num?)?.round() ?? 0,
      counted: (json['counted'] as num?)?.round(),
      difference: (json['difference'] as num?)?.round(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'restaurantId': restaurantId,
        'cashier': cashier,
        'opening': opening,
        'openedAt': openedAt,
        if (closedAt != null) 'closedAt': closedAt,
        'payments': payments,
        'sales': sales,
        'gross': gross,
        'expected': expected,
        if (counted != null) 'counted': counted,
        if (difference != null) 'difference': difference,
      };
}

class PanelData {
  final RestaurantData restaurant;
  final List<OrderRecord> orders;
  final List<ContactRecord> contacts;
  final List<String> links;

  const PanelData({
    required this.restaurant,
    required this.orders,
    required this.contacts,
    required this.links,
  });
}

class PosPanelData {
  final CashShift? active;
  final List<CashShift> shifts;
  final List<ReceiptRecord> receipts;
  final bool bridgeReady;

  const PosPanelData({
    required this.active,
    required this.shifts,
    required this.receipts,
    required this.bridgeReady,
  });
}

class TaxSummaryResult {
  final int base;
  final List<TaxSummaryLine> taxes;
  final int total;

  const TaxSummaryResult({required this.base, required this.taxes, required this.total});
}

TaxSummaryResult computeTaxSummary(List<OrderLineItem> items) {
  final groups = <String, TaxSummaryLine>{};
  var base = 0;
  var total = 0;
  for (final item in items) {
    final gross = item.price * item.quantity;
    total += gross;
    final rate = item.taxRate;
    final tax = rate > 0 ? ((gross * rate) / (10000 + rate)).round() : 0;
    base += gross - tax;
    if (item.taxType.isEmpty || item.taxType == 'ninguno') continue;
    final key = '${item.taxType}:$rate';
    final existing = groups[key];
    if (existing == null) {
      groups[key] = TaxSummaryLine(
        type: item.taxType,
        rate: rate,
        base: gross - tax,
        value: tax,
      );
    } else {
      groups[key] = TaxSummaryLine(
        type: existing.type,
        rate: existing.rate,
        base: existing.base + gross - tax,
        value: existing.value + tax,
      );
    }
  }
  return TaxSummaryResult(base: base, taxes: groups.values.toList(), total: total);
}
