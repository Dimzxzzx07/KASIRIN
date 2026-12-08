/// All KASIRIN domain models with SQLite (de)serialization.
import '../utils/formatters.dart';

class Branch {
  final String id;
  final String name;
  final String address;
  final String phone;
  final int isDefault;
  final String createdAt;
  Branch({required this.id, required this.name, this.address = '', this.phone = '',
      this.isDefault = 0, required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'name': name, 'address': address, 'phone': phone,
        'isDefault': isDefault, 'createdAt': createdAt,
      };
  static Branch fromMap(Map<String, dynamic> m) => Branch(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        address: (m['address'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        isDefault: (m['isDefault'] ?? 0) as int,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class AppUser {
  final String id;
  final String name;
  final String role; // owner | cashier
  final String pinHash;
  final String pattern;
  final int biometricEnabled;
  final String createdAt;
  AppUser({required this.id, required this.name, required this.role,
      required this.pinHash, required this.pattern,
      this.biometricEnabled = 0, required this.createdAt});

  bool get isOwner => role == 'owner';
  Map<String, dynamic> toMap() => {
        'id': id, 'name': name, 'role': role, 'pinHash': pinHash,
        'pattern': pattern, 'biometricEnabled': biometricEnabled,
        'createdAt': createdAt,
      };
  static AppUser fromMap(Map<String, dynamic> m) => AppUser(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        role: (m['role'] ?? 'cashier') as String,
        pinHash: (m['pinHash'] ?? '') as String,
        pattern: (m['pattern'] ?? '') as String,
        biometricEnabled: (m['biometricEnabled'] ?? 0) as int,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class Product {
  final String id;
  final String barcode;
  final String name;
  final String category;
  final String unit;
  final double capitalPrice;
  final double sellPrice;
  final double stock;
  final double minStock;
  final String imagePath;
  final String imageUrl;
  final String expiryDate;
  final int isConsignment;
  final String supplierId;
  final String supplierName;
  final String branchId;
  final String notes;
  final String createdAt;
  final String updatedAt;

  Product({
    required this.id,
    this.barcode = '',
    required this.name,
    this.category = 'Lainnya',
    this.unit = 'pcs',
    this.capitalPrice = 0,
    this.sellPrice = 0,
    this.stock = 0,
    this.minStock = 5,
    this.imagePath = '',
    this.imageUrl = '',
    this.expiryDate = '',
    this.isConsignment = 0,
    this.supplierId = '',
    this.supplierName = '',
    this.branchId = '',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isLow => stock > 0 && stock <= minStock;
  bool get isCritical => stock == 1;
  bool get isOut => stock <= 0;
  double get margin => sellPrice - capitalPrice;

  Map<String, dynamic> toMap() => {
        'id': id, 'barcode': barcode, 'name': name, 'category': category,
        'unit': unit, 'capitalPrice': capitalPrice, 'sellPrice': sellPrice,
        'stock': stock, 'minStock': minStock, 'imagePath': imagePath,
        'imageUrl': imageUrl, 'expiryDate': expiryDate,
        'isConsignment': isConsignment, 'supplierId': supplierId,
        'supplierName': supplierName, 'branchId': branchId, 'notes': notes,
        'createdAt': createdAt, 'updatedAt': updatedAt,
      };

  static Product fromMap(Map<String, dynamic> m) => Product(
        id: m['id'] as String,
        barcode: (m['barcode'] ?? '') as String,
        name: (m['name'] ?? '') as String,
        category: (m['category'] ?? 'Lainnya') as String,
        unit: (m['unit'] ?? 'pcs') as String,
        capitalPrice: ((m['capitalPrice'] ?? 0) as num).toDouble(),
        sellPrice: ((m['sellPrice'] ?? 0) as num).toDouble(),
        stock: ((m['stock'] ?? 0) as num).toDouble(),
        minStock: ((m['minStock'] ?? 5) as num).toDouble(),
        imagePath: (m['imagePath'] ?? '') as String,
        imageUrl: (m['imageUrl'] ?? '') as String,
        expiryDate: (m['expiryDate'] ?? '') as String,
        isConsignment: (m['isConsignment'] ?? 0) as int,
        supplierId: (m['supplierId'] ?? '') as String,
        supplierName: (m['supplierName'] ?? '') as String,
        branchId: (m['branchId'] ?? '') as String,
        notes: (m['notes'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
        updatedAt: (m['updatedAt'] ?? '') as String,
      );

  Product copyWith(Map<String, dynamic> patch) {
    final Map<String, dynamic> base = toMap();
    base.addAll(patch);
    return Product.fromMap(base);
  }
}

class MasterProduct {
  final String barcode;
  final String name;
  final String category;
  final String imageUrl;
  MasterProduct(this.barcode, this.name, this.category, this.imageUrl);
  static MasterProduct fromMap(Map<String, dynamic> m) => MasterProduct(
      (m['barcode'] ?? '') as String, (m['name'] ?? '') as String,
      (m['category'] ?? '') as String, (m['imageUrl'] ?? '') as String);
}

class PriceChange {
  final String id;
  final String productId;
  final String productName;
  final double oldCapital;
  final double newCapital;
  final double oldSell;
  final double newSell;
  final String userName;
  final String changedAt;
  PriceChange({required this.id, required this.productId, required this.productName,
      required this.oldCapital, required this.newCapital, required this.oldSell,
      required this.newSell, required this.userName, required this.changedAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'productId': productId, 'productName': productName,
        'oldCapital': oldCapital, 'newCapital': newCapital,
        'oldSell': oldSell, 'newSell': newSell,
        'userName': userName, 'changedAt': changedAt,
      };
  static PriceChange fromMap(Map<String, dynamic> m) => PriceChange(
        id: m['id'] as String,
        productId: (m['productId'] ?? '') as String,
        productName: (m['productName'] ?? '') as String,
        oldCapital: ((m['oldCapital'] ?? 0) as num).toDouble(),
        newCapital: ((m['newCapital'] ?? 0) as num).toDouble(),
        oldSell: ((m['oldSell'] ?? 0) as num).toDouble(),
        newSell: ((m['newSell'] ?? 0) as num).toDouble(),
        userName: (m['userName'] ?? '') as String,
        changedAt: (m['changedAt'] ?? '') as String,
      );
}

class Supplier {
  final String id;
  final String name;
  final String contact;
  final String phone;
  final String address;
  final String notes;
  final String createdAt;
  Supplier({required this.id, required this.name, this.contact = '', this.phone = '',
      this.address = '', this.notes = '', required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'name': name, 'contact': contact, 'phone': phone,
        'address': address, 'notes': notes, 'createdAt': createdAt,
      };
  static Supplier fromMap(Map<String, dynamic> m) => Supplier(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        contact: (m['contact'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        address: (m['address'] ?? '') as String,
        notes: (m['notes'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class SupplierPrice {
  final String id;
  final String supplierId;
  final String supplierName;
  final String productId;
  final String productName;
  final double price;
  final String updatedAt;
  SupplierPrice({required this.id, required this.supplierId, this.supplierName = '',
      required this.productId, required this.productName, required this.price,
      required this.updatedAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'supplierId': supplierId, 'supplierName': supplierName,
        'productId': productId, 'productName': productName, 'price': price,
        'updatedAt': updatedAt,
      };
  static SupplierPrice fromMap(Map<String, dynamic> m) => SupplierPrice(
        id: m['id'] as String,
        supplierId: (m['supplierId'] ?? '') as String,
        supplierName: (m['supplierName'] ?? '') as String,
        productId: (m['productId'] ?? '') as String,
        productName: (m['productName'] ?? '') as String,
        price: ((m['price'] ?? 0) as num).toDouble(),
        updatedAt: (m['updatedAt'] ?? '') as String,
      );
}

class PurchaseOrder {
  final String id;
  final String poNumber;
  final String supplierId;
  final String supplierName;
  final String status;
  final double total;
  final double paidAmount;
  final String dueDate;
  final String note;
  final String branchId;
  final String createdAt;
  PurchaseOrder({required this.id, required this.poNumber, required this.supplierId,
      required this.supplierName, this.status = 'draft', this.total = 0,
      this.paidAmount = 0, this.dueDate = '', this.note = '', this.branchId = '',
      required this.createdAt});

  double get remaining => total - paidAmount;
  bool get isDebt => paidAmount < total;

  Map<String, dynamic> toMap() => {
        'id': id, 'poNumber': poNumber, 'supplierId': supplierId,
        'supplierName': supplierName, 'status': status, 'total': total,
        'paidAmount': paidAmount, 'dueDate': dueDate, 'note': note,
        'branchId': branchId, 'createdAt': createdAt,
      };
  static PurchaseOrder fromMap(Map<String, dynamic> m) => PurchaseOrder(
        id: m['id'] as String,
        poNumber: (m['poNumber'] ?? '') as String,
        supplierId: (m['supplierId'] ?? '') as String,
        supplierName: (m['supplierName'] ?? '') as String,
        status: (m['status'] ?? 'draft') as String,
        total: ((m['total'] ?? 0) as num).toDouble(),
        paidAmount: ((m['paidAmount'] ?? 0) as num).toDouble(),
        dueDate: (m['dueDate'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        branchId: (m['branchId'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class PurchaseOrderItem {
  final String id;
  final String poId;
  final String productId;
  final String productName;
  final double qty;
  final double receivedQty;
  final double unitCost;
  PurchaseOrderItem({required this.id, required this.poId, required this.productId,
      required this.productName, required this.qty, this.receivedQty = 0,
      required this.unitCost});

  Map<String, dynamic> toMap() => {
        'id': id, 'poId': poId, 'productId': productId, 'productName': productName,
        'qty': qty, 'receivedQty': receivedQty, 'unitCost': unitCost,
      };
  static PurchaseOrderItem fromMap(Map<String, dynamic> m) => PurchaseOrderItem(
        id: m['id'] as String,
        poId: (m['poId'] ?? '') as String,
        productId: (m['productId'] ?? '') as String,
        productName: (m['productName'] ?? '') as String,
        qty: ((m['qty'] ?? 0) as num).toDouble(),
        receivedQty: ((m['receivedQty'] ?? 0) as num).toDouble(),
        unitCost: ((m['unitCost'] ?? 0) as num).toDouble(),
      );
}

class SaleItem {
  final String id;
  final String transactionId;
  final String productId;
  final String productName;
  final double qty;
  final double unitPrice;
  final double capitalPrice;
  final double discount;
  final double subtotal;
  final int isConsignment;
  SaleItem({required this.id, required this.transactionId, required this.productId,
      required this.productName, required this.qty, required this.unitPrice,
      this.capitalPrice = 0, this.discount = 0, required this.subtotal,
      this.isConsignment = 0});

  Map<String, dynamic> toMap() => {
        'id': id, 'transactionId': transactionId, 'productId': productId,
        'productName': productName, 'qty': qty, 'unitPrice': unitPrice,
        'capitalPrice': capitalPrice, 'discount': discount, 'subtotal': subtotal,
        'isConsignment': isConsignment,
      };
  static SaleItem fromMap(Map<String, dynamic> m) => SaleItem(
        id: m['id'] as String,
        transactionId: (m['transactionId'] ?? '') as String,
        productId: (m['productId'] ?? '') as String,
        productName: (m['productName'] ?? '') as String,
        qty: ((m['qty'] ?? 0) as num).toDouble(),
        unitPrice: ((m['unitPrice'] ?? 0) as num).toDouble(),
        capitalPrice: ((m['capitalPrice'] ?? 0) as num).toDouble(),
        discount: ((m['discount'] ?? 0) as num).toDouble(),
        subtotal: ((m['subtotal'] ?? 0) as num).toDouble(),
        isConsignment: (m['isConsignment'] ?? 0) as int,
      );
}

class Sale {
  final String id;
  final String invoiceNo;
  final String cashierId;
  final String cashierName;
  final double subtotal;
  final double discount;
  final String voucherCode;
  final double voucherAmount;
  final double ppnPercent;
  final double ppnAmount;
  final double adminFee;
  final double total;
  final String paymentMethod;
  final double paidAmount;
  final double changeAmount;
  final double cashPortion;
  final double qrisPortion;
  final String customerId;
  final String customerName;
  final int pointsEarned;
  final String status; // paid | debt | void
  final double capitalTotal;
  final String branchId;
  final String note;
  final int synced;
  final String createdAt;
  Sale({
    required this.id,
    required this.invoiceNo,
    required this.cashierId,
    required this.cashierName,
    this.subtotal = 0,
    this.discount = 0,
    this.voucherCode = '',
    this.voucherAmount = 0,
    this.ppnPercent = 0,
    this.ppnAmount = 0,
    this.adminFee = 0,
    this.total = 0,
    required this.paymentMethod,
    this.paidAmount = 0,
    this.changeAmount = 0,
    this.cashPortion = 0,
    this.qrisPortion = 0,
    this.customerId = '',
    this.customerName = '',
    this.pointsEarned = 0,
    this.status = 'paid',
    this.capitalTotal = 0,
    this.branchId = '',
    this.note = '',
    this.synced = 0,
    required this.createdAt,
  });

  double get profit => total - capitalTotal - adminFee;

  Map<String, dynamic> toMap() => {
        'id': id, 'invoiceNo': invoiceNo, 'cashierId': cashierId,
        'cashierName': cashierName, 'subtotal': subtotal, 'discount': discount,
        'voucherCode': voucherCode, 'voucherAmount': voucherAmount,
        'ppnPercent': ppnPercent, 'ppnAmount': ppnAmount, 'adminFee': adminFee,
        'total': total, 'paymentMethod': paymentMethod, 'paidAmount': paidAmount,
        'changeAmount': changeAmount, 'cashPortion': cashPortion,
        'qrisPortion': qrisPortion, 'customerId': customerId,
        'customerName': customerName, 'pointsEarned': pointsEarned,
        'status': status, 'capitalTotal': capitalTotal, 'branchId': branchId,
        'note': note, 'synced': synced, 'createdAt': createdAt,
      };

  static Sale fromMap(Map<String, dynamic> m) => Sale(
        id: m['id'] as String,
        invoiceNo: (m['invoiceNo'] ?? '') as String,
        cashierId: (m['cashierId'] ?? '') as String,
        cashierName: (m['cashierName'] ?? '') as String,
        subtotal: ((m['subtotal'] ?? 0) as num).toDouble(),
        discount: ((m['discount'] ?? 0) as num).toDouble(),
        voucherCode: (m['voucherCode'] ?? '') as String,
        voucherAmount: ((m['voucherAmount'] ?? 0) as num).toDouble(),
        ppnPercent: ((m['ppnPercent'] ?? 0) as num).toDouble(),
        ppnAmount: ((m['ppnAmount'] ?? 0) as num).toDouble(),
        adminFee: ((m['adminFee'] ?? 0) as num).toDouble(),
        total: ((m['total'] ?? 0) as num).toDouble(),
        paymentMethod: (m['paymentMethod'] ?? '') as String,
        paidAmount: ((m['paidAmount'] ?? 0) as num).toDouble(),
        changeAmount: ((m['changeAmount'] ?? 0) as num).toDouble(),
        cashPortion: ((m['cashPortion'] ?? 0) as num).toDouble(),
        qrisPortion: ((m['qrisPortion'] ?? 0) as num).toDouble(),
        customerId: (m['customerId'] ?? '') as String,
        customerName: (m['customerName'] ?? '') as String,
        pointsEarned: ((m['pointsEarned'] ?? 0) as num).toInt(),
        status: (m['status'] ?? 'paid') as String,
        capitalTotal: ((m['capitalTotal'] ?? 0) as num).toDouble(),
        branchId: (m['branchId'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        synced: (m['synced'] ?? 0) as int,
        createdAt: (m['createdAt'] ?? '') as String,
      );

  DateTime get dt => Fmt.parseDate(createdAt);
}

class HeldSale {
  final String id;
  final String label;
  final String cashierName;
  final String itemsJson;
  final String createdAt;
  HeldSale({required this.id, required this.label, required this.cashierName,
      required this.itemsJson, required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'label': label, 'cashierName': cashierName,
        'itemsJson': itemsJson, 'createdAt': createdAt,
      };
  static HeldSale fromMap(Map<String, dynamic> m) => HeldSale(
        id: m['id'] as String,
        label: (m['label'] ?? '') as String,
        cashierName: (m['cashierName'] ?? '') as String,
        itemsJson: (m['itemsJson'] ?? '[]') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class Customer {
  final String id;
  final String name;
  final String phone;
  final String address;
  final int points;
  final double totalSpent;
  final int purchaseCount;
  final String preferences;
  final String lastPurchaseAt;
  final String createdAt;
  Customer({required this.id, required this.name, this.phone = '', this.address = '',
      this.points = 0, this.totalSpent = 0, this.purchaseCount = 0,
      this.preferences = '', this.lastPurchaseAt = '', required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'name': name, 'phone': phone, 'address': address,
        'points': points, 'totalSpent': totalSpent, 'purchaseCount': purchaseCount,
        'preferences': preferences, 'lastPurchaseAt': lastPurchaseAt,
        'createdAt': createdAt,
      };
  static Customer fromMap(Map<String, dynamic> m) => Customer(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        address: (m['address'] ?? '') as String,
        points: ((m['points'] ?? 0) as num).toInt(),
        totalSpent: ((m['totalSpent'] ?? 0) as num).toDouble(),
        purchaseCount: ((m['purchaseCount'] ?? 0) as num).toInt(),
        preferences: (m['preferences'] ?? '') as String,
        lastPurchaseAt: (m['lastPurchaseAt'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class Debt {
  final String id;
  final String customerName;
  final String transactionId;
  final double totalAmount;
  final double paidAmount;
  final String dueDate;
  final String status; // active | settled
  final String note;
  final String createdAt;
  Debt({required this.id, required this.customerName, this.transactionId = '',
      required this.totalAmount, this.paidAmount = 0, this.dueDate = '',
      this.status = 'active', this.note = '', required this.createdAt});

  double get remaining => totalAmount - paidAmount;
  bool get isOverdue =>
      status == 'active' && dueDate.isNotEmpty && DateTime.tryParse(dueDate) != null &&
      DateTime.parse(dueDate).isBefore(DateTime.now());

  Map<String, dynamic> toMap() => {
        'id': id, 'customerName': customerName, 'transactionId': transactionId,
        'totalAmount': totalAmount, 'paidAmount': paidAmount, 'dueDate': dueDate,
        'status': status, 'note': note, 'createdAt': createdAt,
      };
  static Debt fromMap(Map<String, dynamic> m) => Debt(
        id: m['id'] as String,
        customerName: (m['customerName'] ?? '') as String,
        transactionId: (m['transactionId'] ?? '') as String,
        totalAmount: ((m['totalAmount'] ?? 0) as num).toDouble(),
        paidAmount: ((m['paidAmount'] ?? 0) as num).toDouble(),
        dueDate: (m['dueDate'] ?? '') as String,
        status: (m['status'] ?? 'active') as String,
        note: (m['note'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class DebtPayment {
  final String id;
  final String debtId;
  final double amount;
  final String method;
  final String userName;
  final String paidAt;
  DebtPayment({required this.id, required this.debtId, required this.amount,
      this.method = 'Tunai', this.userName = '', required this.paidAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'debtId': debtId, 'amount': amount, 'method': method,
        'userName': userName, 'paidAt': paidAt,
      };
  static DebtPayment fromMap(Map<String, dynamic> m) => DebtPayment(
        id: m['id'] as String,
        debtId: (m['debtId'] ?? '') as String,
        amount: ((m['amount'] ?? 0) as num).toDouble(),
        method: (m['method'] ?? 'Tunai') as String,
        userName: (m['userName'] ?? '') as String,
        paidAt: (m['paidAt'] ?? '') as String,
      );
}

class Expense {
  final String id;
  final String category;
  final String description;
  final double amount;
  final String wallet;
  final String userName;
  final String branchId;
  final String createdAt;
  Expense({required this.id, required this.category, required this.description,
      required this.amount, this.wallet = 'Kas Toko', this.userName = '',
      this.branchId = '', required this.createdAt});

  DateTime get dt => Fmt.parseDate(createdAt);

  Map<String, dynamic> toMap() => {
        'id': id, 'category': category, 'description': description,
        'amount': amount, 'wallet': wallet, 'userName': userName,
        'branchId': branchId, 'createdAt': createdAt,
      };
  static Expense fromMap(Map<String, dynamic> m) => Expense(
        id: m['id'] as String,
        category: (m['category'] ?? 'Lainnya') as String,
        description: (m['description'] ?? '') as String,
        amount: ((m['amount'] ?? 0) as num).toDouble(),
        wallet: (m['wallet'] ?? 'Kas Toko') as String,
        userName: (m['userName'] ?? '') as String,
        branchId: (m['branchId'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class Promo {
  final String id;
  final String code;
  final String type; // percent | nominal
  final double value;
  final double minPurchase;
  final double maxDiscount;
  final String activeFrom;
  final String activeUntil;
  final int isActive;
  final int usageLimit;
  final int usedCount;
  final String description;
  final String createdAt;
  Promo({required this.id, required this.code, required this.type, required this.value,
      this.minPurchase = 0, this.maxDiscount = 0, this.activeFrom = '',
      this.activeUntil = '', this.isActive = 1, this.usageLimit = 0,
      this.usedCount = 0, this.description = '', required this.createdAt});

  bool get usable {
    if (isActive != 1) return false;
    final DateTime now = DateTime.now();
    if (activeFrom.isNotEmpty && DateTime.tryParse(activeFrom) != null &&
        now.isBefore(DateTime.parse(activeFrom))) return false;
    if (activeUntil.isNotEmpty && DateTime.tryParse(activeUntil) != null &&
        now.isAfter(DateTime.parse(activeUntil))) return false;
    if (usageLimit > 0 && usedCount >= usageLimit) return false;
    return true;
  }

  double discountFor(double amount) {
    if (amount < minPurchase) return 0;
    double d = type == 'percent' ? amount * value / 100 : value;
    if (maxDiscount > 0) d = d > maxDiscount ? maxDiscount : d;
    if (d > amount) d = amount;
    return d;
  }

  Map<String, dynamic> toMap() => {
        'id': id, 'code': code, 'type': type, 'value': value,
        'minPurchase': minPurchase, 'maxDiscount': maxDiscount,
        'activeFrom': activeFrom, 'activeUntil': activeUntil,
        'isActive': isActive, 'usageLimit': usageLimit, 'usedCount': usedCount,
        'description': description, 'createdAt': createdAt,
      };
  static Promo fromMap(Map<String, dynamic> m) => Promo(
        id: m['id'] as String,
        code: (m['code'] ?? '') as String,
        type: (m['type'] ?? 'nominal') as String,
        value: ((m['value'] ?? 0) as num).toDouble(),
        minPurchase: ((m['minPurchase'] ?? 0) as num).toDouble(),
        maxDiscount: ((m['maxDiscount'] ?? 0) as num).toDouble(),
        activeFrom: (m['activeFrom'] ?? '') as String,
        activeUntil: (m['activeUntil'] ?? '') as String,
        isActive: (m['isActive'] ?? 1) as int,
        usageLimit: ((m['usageLimit'] ?? 0) as num).toInt(),
        usedCount: ((m['usedCount'] ?? 0) as num).toInt(),
        description: (m['description'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class ConsignmentDue {
  final String id;
  final String supplierId;
  final String supplierName;
  final String productId;
  final String productName;
  final double qty;
  final double costPrice;
  final String status; // unpaid | settled
  final String settledAt;
  final String transactionId;
  final String createdAt;
  ConsignmentDue({required this.id, required this.supplierId, required this.supplierName,
      required this.productId, required this.productName, required this.qty,
      required this.costPrice, this.status = 'unpaid', this.settledAt = '',
      this.transactionId = '', required this.createdAt});

  double get amount => qty * costPrice;

  Map<String, dynamic> toMap() => {
        'id': id, 'supplierId': supplierId, 'supplierName': supplierName,
        'productId': productId, 'productName': productName, 'qty': qty,
        'costPrice': costPrice, 'status': status, 'settledAt': settledAt,
        'transactionId': transactionId, 'createdAt': createdAt,
      };
  static ConsignmentDue fromMap(Map<String, dynamic> m) => ConsignmentDue(
        id: m['id'] as String,
        supplierId: (m['supplierId'] ?? '') as String,
        supplierName: (m['supplierName'] ?? '') as String,
        productId: (m['productId'] ?? '') as String,
        productName: (m['productName'] ?? '') as String,
        qty: ((m['qty'] ?? 0) as num).toDouble(),
        costPrice: ((m['costPrice'] ?? 0) as num).toDouble(),
        status: (m['status'] ?? 'unpaid') as String,
        settledAt: (m['settledAt'] ?? '') as String,
        transactionId: (m['transactionId'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class AuditLog {
  final String id;
  final String userName;
  final String role;
  final String action;
  final String detail;
  final String createdAt;
  AuditLog({required this.id, required this.userName, required this.role,
      required this.action, required this.detail, required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'userName': userName, 'role': role, 'action': action,
        'detail': detail, 'createdAt': createdAt,
      };
  static AuditLog fromMap(Map<String, dynamic> m) => AuditLog(
        id: m['id'] as String,
        userName: (m['userName'] ?? '') as String,
        role: (m['role'] ?? '') as String,
        action: (m['action'] ?? '') as String,
        detail: (m['detail'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type; // stock | expiry | debt | supplier | sync | security | info
  final int isRead;
  final String createdAt;
  AppNotification({required this.id, required this.title, required this.body,
      required this.type, this.isRead = 0, required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'title': title, 'body': body, 'type': type,
        'isRead': isRead, 'createdAt': createdAt,
      };
  DateTime get dt => Fmt.parseDate(createdAt);

  static AppNotification fromMap(Map<String, dynamic> m) => AppNotification(
        id: m['id'] as String,
        title: (m['title'] ?? '') as String,
        body: (m['body'] ?? '') as String,
        type: (m['type'] ?? 'info') as String,
        isRead: (m['isRead'] ?? 0) as int,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class LedgerEntry {
  final String id;
  final String date;
  final String refType;
  final String refId;
  final String account;
  final String description;
  final double debit;
  final double credit;
  final String branchId;
  final String createdAt;
  LedgerEntry({required this.id, required this.date, required this.refType,
      required this.refId, required this.account, required this.description,
      required this.debit, required this.credit, this.branchId = '',
      required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'date': date, 'refType': refType, 'refId': refId,
        'account': account, 'description': description, 'debit': debit,
        'credit': credit, 'branchId': branchId, 'createdAt': createdAt,
      };
  static LedgerEntry fromMap(Map<String, dynamic> m) => LedgerEntry(
        id: m['id'] as String,
        date: (m['date'] ?? '') as String,
        refType: (m['refType'] ?? '') as String,
        refId: (m['refId'] ?? '') as String,
        account: (m['account'] ?? '') as String,
        description: (m['description'] ?? '') as String,
        debit: ((m['debit'] ?? 0) as num).toDouble(),
        credit: ((m['credit'] ?? 0) as num).toDouble(),
        branchId: (m['branchId'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class CashReconciliation {
  final String id;
  final String date;
  final double systemCash;
  final double physicalCash;
  final double difference;
  final String note;
  final String userName;
  final String createdAt;
  CashReconciliation({required this.id, required this.date, required this.systemCash,
      required this.physicalCash, required this.difference, this.note = '',
      this.userName = '', required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'date': date, 'systemCash': systemCash,
        'physicalCash': physicalCash, 'difference': difference, 'note': note,
        'userName': userName, 'createdAt': createdAt,
      };
  static CashReconciliation fromMap(Map<String, dynamic> m) => CashReconciliation(
        id: m['id'] as String,
        date: (m['date'] ?? '') as String,
        systemCash: ((m['systemCash'] ?? 0) as num).toDouble(),
        physicalCash: ((m['physicalCash'] ?? 0) as num).toDouble(),
        difference: ((m['difference'] ?? 0) as num).toDouble(),
        note: (m['note'] ?? '') as String,
        userName: (m['userName'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class Wallet {
  final String id;
  final String name;
  final String type; // store | personal
  final double balance;
  final String updatedAt;
  Wallet({required this.id, required this.name, required this.type,
      required this.balance, required this.updatedAt});

  bool get isStore => type == 'store';
  Map<String, dynamic> toMap() => {
        'id': id, 'name': name, 'type': type, 'balance': balance,
        'updatedAt': updatedAt,
      };
  static Wallet fromMap(Map<String, dynamic> m) => Wallet(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        type: (m['type'] ?? 'store') as String,
        balance: ((m['balance'] ?? 0) as num).toDouble(),
        updatedAt: (m['updatedAt'] ?? '') as String,
      );
}

class OmzetTarget {
  final String id;
  final String period; // daily | weekly | monthly
  final double amount;
  final String createdAt;
  OmzetTarget({required this.id, required this.period, required this.amount,
      required this.createdAt});

  Map<String, dynamic> toMap() =>
      {'id': id, 'period': period, 'amount': amount, 'createdAt': createdAt};
  static OmzetTarget fromMap(Map<String, dynamic> m) => OmzetTarget(
        id: m['id'] as String,
        period: (m['period'] ?? 'daily') as String,
        amount: ((m['amount'] ?? 0) as num).toDouble(),
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class SyncQueueItem {
  final String id;
  final String entity;
  final String payload;
  final String createdAt;
  final String syncedAt;
  SyncQueueItem({required this.id, required this.entity, required this.payload,
      required this.createdAt, this.syncedAt = ''});

  bool get isSynced => syncedAt.isNotEmpty;

  Map<String, dynamic> toMap() => {
        'id': id, 'entity': entity, 'payload': payload, 'createdAt': createdAt,
        'syncedAt': syncedAt,
      };
  static SyncQueueItem fromMap(Map<String, dynamic> m) => SyncQueueItem(
        id: m['id'] as String,
        entity: (m['entity'] ?? '') as String,
        payload: (m['payload'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
        syncedAt: (m['syncedAt'] ?? '') as String,
      );
}

class ProductBatch {
  final String id;
  final String productId;
  final String productName;
  final String batchCode;
  final String expiryDate;
  final double qty;
  final String createdAt;
  ProductBatch({required this.id, required this.productId, this.productName = '',
      this.batchCode = '', required this.expiryDate, required this.qty,
      required this.createdAt});

  DateTime get expiryDt => Fmt.parseDate(expiryDate);

  Map<String, dynamic> toMap() => {
        'id': id, 'productId': productId, 'productName': productName,
        'batchCode': batchCode, 'expiryDate': expiryDate, 'qty': qty,
        'createdAt': createdAt,
      };
  static ProductBatch fromMap(Map<String, dynamic> m) => ProductBatch(
        id: m['id'] as String,
        productId: (m['productId'] ?? '') as String,
        productName: (m['productName'] ?? '') as String,
        batchCode: (m['batchCode'] ?? '') as String,
        expiryDate: (m['expiryDate'] ?? '') as String,
        qty: ((m['qty'] ?? 0) as num).toDouble(),
        createdAt: (m['createdAt'] ?? '') as String,
      );
}

class AiMessage {
  final String id;
  final String role; // user | assistant
  final String content;
  final String chartSpec; // JSON when the assistant produced a chart
  final String createdAt;
  AiMessage({required this.id, required this.role, required this.content,
      this.chartSpec = '', required this.createdAt});

  Map<String, dynamic> toMap() => {
        'id': id, 'role': role, 'content': content, 'chartSpec': chartSpec,
        'createdAt': createdAt,
      };
  static AiMessage fromMap(Map<String, dynamic> m) => AiMessage(
        id: m['id'] as String,
        role: (m['role'] ?? 'user') as String,
        content: (m['content'] ?? '') as String,
        chartSpec: (m['chartSpec'] ?? '') as String,
        createdAt: (m['createdAt'] ?? '') as String,
      );
}
