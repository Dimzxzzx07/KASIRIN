/// Plain data models mapped to the local SQLite database.
class StoreModel {
  final int? id;
  final String name, address, phone;
  final int isActive;
  StoreModel({this.id, required this.name, this.address = '', this.phone = '', this.isActive = 0});

  Map<String, dynamic> toMap() =>
      {'name': name, 'address': address, 'phone': phone, 'is_active': isActive, 'created_at': DateTime.now().toIso8601String()};
  factory StoreModel.fromMap(Map<String, dynamic> m) => StoreModel(
      id: m['id'] as int?, name: m['name'] as String? ?? '', address: m['address'] as String? ?? '', phone: m['phone'] as String? ?? '', isActive: m['is_active'] as int? ?? 0);
}

class Product {
  final int? id;
  final String barcode, name, unit;
  final int categoryId, stock, minStock;
  final int? supplierId;
  final double costPrice, sellPrice;
  final int isConsignment;
  final String? imageUrl, expiryDate;
  final int expiryAlertDays;
  Product({
    this.id, this.barcode = '', required this.name, this.categoryId = 0,
    this.costPrice = 0, this.sellPrice = 0, this.stock = 0, this.minStock = 5,
    this.unit = 'pcs', this.imageUrl, this.supplierId, this.isConsignment = 0,
    this.expiryDate, this.expiryAlertDays = 7,
  });

  double get margin => sellPrice - costPrice;
  bool get isLow => stock <= minStock;
  bool get isCritical => stock <= 1;

  Map<String, dynamic> toMap() => {
        'barcode': barcode, 'name': name, 'category_id': categoryId,
        'cost_price': costPrice, 'sell_price': sellPrice, 'stock': stock,
        'min_stock': minStock, 'unit': unit, 'image_url': imageUrl,
        'supplier_id': supplierId, 'is_consignment': isConsignment,
        'expiry_date': expiryDate, 'expiry_alert_days': expiryAlertDays,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };
  factory Product.fromMap(Map<String, dynamic> m) => Product(
        id: m['id'] as int?, barcode: m['barcode'] as String? ?? '',
        name: m['name'] as String? ?? '', categoryId: m['category_id'] as int? ?? 0,
        costPrice: (m['cost_price'] as num?)?.toDouble() ?? 0,
        sellPrice: (m['sell_price'] as num?)?.toDouble() ?? 0,
        stock: m['stock'] as int? ?? 0, minStock: m['min_stock'] as int? ?? 5,
        unit: m['unit'] as String? ?? 'pcs', imageUrl: m['image_url'] as String?,
        supplierId: m['supplier_id'] as int?, isConsignment: m['is_consignment'] as int? ?? 0,
        expiryDate: m['expiry_date'] as String?,
        expiryAlertDays: m['expiry_alert_days'] as int? ?? 7,
      );
}

class CartItem {
  final Product product;
  int qty;
  double manualPrice;
  CartItem(this.product, {this.qty = 1, double? manualPrice}) : manualPrice = manualPrice ?? product.sellPrice;
  double get subtotal => qty * manualPrice;
}

class Customer {
  final int? id;
  final String name, phone;
  final int points, visitCount;
  final double totalSpent;
  final String? lastVisit;
  Customer({this.id, required this.name, this.phone = '', this.points = 0, this.totalSpent = 0, this.visitCount = 0, this.lastVisit});
  Map<String, dynamic> toMap() => {'name': name, 'phone': phone, 'points': points, 'total_spent': totalSpent, 'visit_count': visitCount, 'last_visit': lastVisit, 'created_at': DateTime.now().toIso8601String()};
  factory Customer.fromMap(Map<String, dynamic> m) => Customer(
      id: m['id'] as int?, name: m['name'] as String? ?? '', phone: m['phone'] as String? ?? '',
      points: m['points'] as int? ?? 0, totalSpent: (m['total_spent'] as num?)?.toDouble() ?? 0,
      visitCount: m['visit_count'] as int? ?? 0, lastVisit: m['last_visit'] as String?);
}

class Txn {
  final int? id;
  final String invoiceNo, paymentType, status;
  final int storeId;
  final int? customerId;
  final String cashier;
  final double subtotal, discount, tax, adminFee, total, paid, changeAmount;
  final String? qrisStatus, note;
  final String createdAt;
  Txn({
    this.id, required this.invoiceNo, this.storeId = 1, this.cashier = 'owner',
    this.customerId, this.subtotal = 0, this.discount = 0, this.tax = 0,
    this.adminFee = 0, this.total = 0, this.paymentType = 'tunai',
    this.paid = 0, this.changeAmount = 0, this.qrisStatus, this.note, this.status = 'ok',
    String? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toMap() => {
        'invoice_no': invoiceNo, 'store_id': storeId, 'cashier': cashier,
        'customer_id': customerId, 'subtotal': subtotal, 'discount': discount,
        'tax': tax, 'admin_fee': adminFee, 'total': total,
        'payment_type': paymentType, 'paid': paid, 'change_amount': changeAmount,
        'qris_status': qrisStatus, 'note': note, 'status': status, 'created_at': createdAt,
      };
  factory Txn.fromMap(Map<String, dynamic> m) => Txn(
      id: m['id'] as int?, invoiceNo: m['invoice_no'] as String? ?? '',
      storeId: m['store_id'] as int? ?? 1, cashier: m['cashier'] as String? ?? '',
      customerId: m['customer_id'] as int?,
      subtotal: (m['subtotal'] as num?)?.toDouble() ?? 0,
      discount: (m['discount'] as num?)?.toDouble() ?? 0,
      tax: (m['tax'] as num?)?.toDouble() ?? 0,
      adminFee: (m['admin_fee'] as num?)?.toDouble() ?? 0,
      total: (m['total'] as num?)?.toDouble() ?? 0,
      paymentType: m['payment_type'] as String? ?? 'tunai',
      paid: (m['paid'] as num?)?.toDouble() ?? 0,
      changeAmount: (m['change_amount'] as num?)?.toDouble() ?? 0,
      qrisStatus: m['qris_status'] as String?, note: m['note'] as String?,
      status: m['status'] as String? ?? 'ok', createdAt: m['created_at'] as String?);
}

class TxnItem {
  final int? id;
  final int transactionId, qty;
  final int? productId;
  final String name;
  final double price, cost, subtotal;
  TxnItem({this.id, this.transactionId = 0, this.productId, required this.name, this.qty = 1, this.price = 0, this.cost = 0, double? subtotal})
      : subtotal = subtotal ?? qty * price;
  Map<String, dynamic> toMap() => {'transaction_id': transactionId, 'product_id': productId, 'name': name, 'qty': qty, 'price': price, 'cost': cost, 'subtotal': subtotal};
  factory TxnItem.fromMap(Map<String, dynamic> m) => TxnItem(
      id: m['id'] as int?, transactionId: m['transaction_id'] as int? ?? 0,
      productId: m['product_id'] as int?, name: m['name'] as String? ?? '',
      qty: m['qty'] as int? ?? 1, price: (m['price'] as num?)?.toDouble() ?? 0,
      cost: (m['cost'] as num?)?.toDouble() ?? 0,
      subtotal: (m['subtotal'] as num?)?.toDouble() ?? 0);
}

class Kasbon {
  final int? id;
  final int? transactionId;
  final String name, phone, status;
  final double amount, paidAmount;
  final String? dueDate;
  final String createdAt;
  Kasbon({this.id, this.transactionId, required this.name, this.phone = '', this.amount = 0, this.paidAmount = 0, this.dueDate, this.status = 'open', String? createdAt})
      : createdAt = createdAt ?? DateTime.now().toIso8601String();
  double get remaining => amount - paidAmount;
  Map<String, dynamic> toMap() => {'transaction_id': transactionId, 'name': name, 'phone': phone, 'amount': amount, 'paid_amount': paidAmount, 'due_date': dueDate, 'status': status, 'created_at': createdAt};
  factory Kasbon.fromMap(Map<String, dynamic> m) => Kasbon(
      id: m['id'] as int?, transactionId: m['transaction_id'] as int?,
      name: m['name'] as String? ?? '', phone: m['phone'] as String? ?? '',
      amount: (m['amount'] as num?)?.toDouble() ?? 0,
      paidAmount: (m['paid_amount'] as num?)?.toDouble() ?? 0,
      dueDate: m['due_date'] as String?, status: m['status'] as String? ?? 'open',
      createdAt: m['created_at'] as String?);
}

class Promo {
  final int? id;
  final String code, name, type;
  final double value, minPurchase;
  final int active;
  Promo({this.id, required this.code, required this.name, this.type = 'percent', this.value = 0, this.minPurchase = 0, this.active = 1});
  Map<String, dynamic> toMap() => {'code': code, 'name': name, 'type': type, 'value': value, 'min_purchase': minPurchase, 'active': active, 'created_at': DateTime.now().toIso8601String()};
  factory Promo.fromMap(Map<String, dynamic> m) => Promo(
      id: m['id'] as int?, code: m['code'] as String? ?? '', name: m['name'] as String? ?? '',
      type: m['type'] as String? ?? 'percent', value: (m['value'] as num?)?.toDouble() ?? 0,
      minPurchase: (m['min_purchase'] as num?)?.toDouble() ?? 0, active: m['active'] as int? ?? 1);
}

class Expense {
  final int? id;
  final String category, description;
  final double amount;
  final int isPrivate;
  final String? createdAt;
  Expense({this.id, required this.category, this.description = '', this.amount = 0, this.isPrivate = 0, this.createdAt});
  Map<String, dynamic> toMap() => {'category': category, 'description': description, 'amount': amount, 'is_private': isPrivate, 'created_at': createdAt ?? DateTime.now().toIso8601String()};
  factory Expense.fromMap(Map<String, dynamic> m) => Expense(
      id: m['id'] as int?, category: m['category'] as String? ?? '',
      description: m['description'] as String? ?? '',
      amount: (m['amount'] as num?)?.toDouble() ?? 0, isPrivate: m['is_private'] as int? ?? 0,
      createdAt: m['created_at'] as String?);
}

class Supplier {
  final int? id;
  final String name, phone, address;
  final int termDays;
  Supplier({this.id, required this.name, this.phone = '', this.address = '', this.termDays = 0});
  Map<String, dynamic> toMap() => {'name': name, 'phone': phone, 'address': address, 'term_days': termDays, 'created_at': DateTime.now().toIso8601String()};
  factory Supplier.fromMap(Map<String, dynamic> m) => Supplier(
      id: m['id'] as int?, name: m['name'] as String? ?? '', phone: m['phone'] as String? ?? '',
      address: m['address'] as String? ?? '', termDays: m['term_days'] as int? ?? 0);
}

class SupplierDebt {
  final int? id;
  final int supplierId;
  final String ref, status;
  final double amount, paidAmount;
  final String? dueDate;
  SupplierDebt({this.id, required this.supplierId, this.ref = '', this.amount = 0, this.paidAmount = 0, this.dueDate, this.status = 'open'});
  double get remaining => amount - paidAmount;
  Map<String, dynamic> toMap() => {'supplier_id': supplierId, 'ref': ref, 'amount': amount, 'paid_amount': paidAmount, 'due_date': dueDate, 'status': status, 'created_at': DateTime.now().toIso8601String()};
  factory SupplierDebt.fromMap(Map<String, dynamic> m) => SupplierDebt(
      id: m['id'] as int?, supplierId: m['supplier_id'] as int? ?? 0, ref: m['ref'] as String? ?? '',
      amount: (m['amount'] as num?)?.toDouble() ?? 0, paidAmount: (m['paid_amount'] as num?)?.toDouble() ?? 0,
      dueDate: m['due_date'] as String?, status: m['status'] as String? ?? 'open');
}

class PurchaseOrder {
  final int? id;
  final String poNo, status;
  final int supplierId;
  final double total;
  final String? expectedAt;
  final String createdAt;
  PurchaseOrder({this.id, required this.poNo, required this.supplierId, this.status = 'draft', this.total = 0, this.expectedAt, String? createdAt})
      : createdAt = createdAt ?? DateTime.now().toIso8601String();
  Map<String, dynamic> toMap() => {'po_no': poNo, 'supplier_id': supplierId, 'status': status, 'total': total, 'expected_at': expectedAt, 'created_at': createdAt};
  factory PurchaseOrder.fromMap(Map<String, dynamic> m) => PurchaseOrder(
      id: m['id'] as int?, poNo: m['po_no'] as String? ?? '', supplierId: m['supplier_id'] as int? ?? 0,
      status: m['status'] as String? ?? 'draft', total: (m['total'] as num?)?.toDouble() ?? 0,
      expectedAt: m['expected_at'] as String?, createdAt: m['created_at'] as String?);
}

class PoItem {
  final int? id;
  final int poId, qty, qtyReceived;
  final int? productId;
  final String name;
  final double cost;
  PoItem({this.id, this.poId = 0, this.productId, required this.name, this.qty = 0, this.qtyReceived = 0, this.cost = 0});
  Map<String, dynamic> toMap() => {'po_id': poId, 'product_id': productId, 'name': name, 'qty': qty, 'qty_received': qtyReceived, 'cost': cost};
  factory PoItem.fromMap(Map<String, dynamic> m) => PoItem(
      id: m['id'] as int?, poId: m['po_id'] as int? ?? 0, productId: m['product_id'] as int?,
      name: m['name'] as String? ?? '', qty: m['qty'] as int? ?? 0,
      qtyReceived: m['qty_received'] as int? ?? 0, cost: (m['cost'] as num?)?.toDouble() ?? 0);
}

class Opname {
  final int? id;
  final String code, status, note;
  final String createdAt;
  final String? closedAt;
  Opname({this.id, required this.code, this.status = 'open', this.note = '', String? createdAt, this.closedAt})
      : createdAt = createdAt ?? DateTime.now().toIso8601String();
  Map<String, dynamic> toMap() => {'code': code, 'status': status, 'note': note, 'created_at': createdAt, 'closed_at': closedAt};
  factory Opname.fromMap(Map<String, dynamic> m) => Opname(
      id: m['id'] as int?, code: m['code'] as String? ?? '', status: m['status'] as String? ?? 'open',
      note: m['note'] as String? ?? '', createdAt: m['created_at'] as String?, closedAt: m['closed_at'] as String?);
}

class OpnameItem {
  final int? id;
  final int opnameId, systemStock, actualStock, diff;
  final int? productId;
  final String name, reason;
  OpnameItem({this.id, this.opnameId = 0, this.productId, required this.name, this.systemStock = 0, this.actualStock = 0, this.diff = 0, this.reason = ''});
  Map<String, dynamic> toMap() => {'opname_id': opnameId, 'product_id': productId, 'name': name, 'system_stock': systemStock, 'actual_stock': actualStock, 'diff': diff, 'reason': reason};
  factory OpnameItem.fromMap(Map<String, dynamic> m) => OpnameItem(
      id: m['id'] as int?, opnameId: m['opname_id'] as int? ?? 0, productId: m['product_id'] as int?,
      name: m['name'] as String? ?? '', systemStock: m['system_stock'] as int? ?? 0,
      actualStock: m['actual_stock'] as int? ?? 0, diff: m['diff'] as int? ?? 0,
      reason: m['reason'] as String? ?? '');
}

class AuditLog {
  final int? id;
  final String user, action, detail;
  final String createdAt;
  AuditLog({this.id, required this.user, required this.action, this.detail = '', String? createdAt})
      : createdAt = createdAt ?? DateTime.now().toIso8601String();
  Map<String, dynamic> toMap() => {'user': user, 'action': action, 'detail': detail, 'created_at': createdAt};
  factory AuditLog.fromMap(Map<String, dynamic> m) => AuditLog(
      id: m['id'] as int?, user: m['user'] as String? ?? '', action: m['action'] as String? ?? '',
      detail: m['detail'] as String? ?? '', createdAt: m['created_at'] as String?);
}

class AppNotification {
  final int? id;
  final String type, title, body;
  final int isRead;
  final String createdAt;
  AppNotification({this.id, required this.type, required this.title, this.body = '', this.isRead = 0, String? createdAt})
      : createdAt = createdAt ?? DateTime.now().toIso8601String();
  Map<String, dynamic> toMap() => {'type': type, 'title': title, 'body': body, 'is_read': isRead, 'created_at': createdAt};
  factory AppNotification.fromMap(Map<String, dynamic> m) => AppNotification(
      id: m['id'] as int?, type: m['type'] as String? ?? '', title: m['title'] as String? ?? '',
      body: m['body'] as String? ?? '', isRead: m['is_read'] as int? ?? 0,
      createdAt: m['created_at'] as String?);
}

/// Chart specification produced by Gemini function calling.
class ChartSpec {
  final String type, title, series1;
  final List<String> labels;
  final List<double> values, values2;
  final String? series2;
  ChartSpec({
    required this.type, required this.title, required this.labels,
    required this.values, this.values2 = const [], this.series1 = 'Nilai', this.series2,
  });
}
