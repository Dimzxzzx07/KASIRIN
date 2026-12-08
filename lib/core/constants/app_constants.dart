/// Central constants for KASIRIN including official sponsor identity.
class AppConstants {
  static const String appName = 'KASIRIN';
  static const String appVersion = '1.0.0';
  static const String appTagline = 'Smart POS & Manajemen Warung';

  // ---------- Official sponsor identity ----------
  static const String sponsorName = 'Pramuka Ambalan Habibie & Ainun';
  static const String sponsorBase = 'Pangkalan SMK Tri Dharma 2 Bogor';
  static const String sponsorFull =
      'Sponsored by Pramuka Ambalan Habibie & Ainun - Pangkalan SMK Tri Dharma 2 Bogor';
  static const String sponsorShort =
      'Sponsored by Pramuka Ambalan Habibie & Ainun - SMK Tri Dharma 2 Bogor';
  static const String watermarkText = 'SMK TRI DHARMA 2 BOGOR';

  // ---------- Roles ----------
  static const String roleOwner = 'owner';
  static const String roleCashier = 'cashier';

  // ---------- Defaults ----------
  static const double pointsDivider = 10000; // 1 point per Rp 10.000 spending
  static const String defaultOwnerPin = '123456';
  static const String defaultCashierPin = '111111';
  static const String defaultOwnerPattern = '0,1,2,4,6,7,8';
  static const String defaultCashierPattern = '0,3,6,7,8';

  // ---------- Product categories ----------
  static const List<String> categories = [
    'Makanan',
    'Minuman',
    'Sembako',
    'Rokok',
    'Kebutuhan Rumah',
    'Lainnya',
  ];

  // ---------- Expense categories ----------
  static const List<String> expenseCategories = [
    'Utilitas',
    'Sewa',
    'Gaji',
    'Supplier',
    'Transport',
    'Plastik/Kemasan',
    'Lainnya',
  ];

  // ---------- Payment methods ----------
  static const String payCash = 'Tunai';
  static const String payDebt = 'Kasbon';
  static const String payQris = 'QRIS';
  static const String paySplit = 'Split (Tunai + QRIS)';

  // ---------- Purchase order statuses ----------
  static const String poDraft = 'draft';
  static const String poOrdered = 'dipesan';
  static const String poPartial = 'diterima sebagian';
  static const String poDone = 'selesai';

  // ---------- QRIS gateways ----------
  static const String gwGapura = 'gapura';
  static const String gwMidtrans = 'midtrans';
  static const String gwOrderKuota = 'orderkuota';

  static const Map<String, String> gatewayNames = {
    gwGapura: 'Gapura Dana',
    gwMidtrans: 'Midtrans',
    gwOrderKuota: 'Order Kuota',
  };

  static const List<String> chartTypes = [
    'bar',
    'line',
    'pie',
    'donut',
    'area',
    'stackedBar',
    'horizontalBar',
    'scatter',
    'radar',
    'comboBarLine',
  ];
}
