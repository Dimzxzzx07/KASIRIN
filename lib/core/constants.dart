/// Branding, sponsor and application-wide constants.
class App {
  static const String name = 'KASIRIN';
  static const String version = '1.1.1';
  static const String tagline = 'Kasir Pintar Warung & Toko';

  /// Official sponsor — shown on splash, lock screen, sidebar, about page,
  /// receipt watermark and every PDF report footer.
  static const String sponsorName = 'Pramuka Ambalan Habibie & Ainun';
  static const String sponsorBase = 'Pangkalan SMK Tri Dharma 2 Bogor';
  static const String sponsorLine =
      'Sponsored by $sponsorName - $sponsorBase';
  static const String watermarkText = 'SMK TRI DHARMA 2 BOGOR';

  static const String geminiDefaultModel = 'gemini-2.0-flash';
  static const String openFoodFactsBase =
      'https://world.openfoodfacts.org/api/v2/product';

  /// Chart types supported by AI function calling (>= 10 types).
  static const List<String> chartTypes = [
    'bar', 'line', 'pie', 'donut', 'area',
    'stacked_bar', 'horizontal_bar', 'scatter', 'radar', 'combo',
  ];
}

/// Settings keys stored in the local SQLite `settings` table.
class SK {
  static const onboarded = 'onboarded';
  static const themeMode = 'theme_mode'; // system | light | dark
  static const taxPercent = 'tax_percent';
  static const pointRate = 'point_rate'; // spend per 1 point
  static const alertSound = 'alert_sound'; // low stock "tit" 1/0
  static const targetDaily = 'target_daily';
  static const targetWeekly = 'target_weekly';
  static const targetMonthly = 'target_monthly';

  // App lock (all optional; fresh install = no password required)
  static const lockEnabled = 'lock_enabled';
  static const lockMethod = 'lock_method'; // pin | pattern | biometric
  static const lockPinHash = 'lock_pin_hash';
  static const lockPatternHash = 'lock_pattern_hash';
  static const biometricEnabled = 'biometric_enabled';
  static const cashierPinHash = 'cashier_pin_hash';
  // Set ONLY when the user personally completed a lock setup inside
  // Settings -> Keamanan (v1.1.1+). Older installs never have it, which lets
  // the upgrade migration detect locks that were never user-configured.
  static const lockSetupConfirmed = 'lock_setup_confirmed';
  static const appVersion = 'app_version';

  // Receipt / store
  static const receiptFooter = 'receipt_footer';
  static const paperWidth = 'paper_width'; // 58 | 80
  static const receiptCopies = 'receipt_copies';

  // QRIS
  static const qrisProvider = 'qris_provider'; // gapura | midtrans | orderkuota
  static const qrisApiUrl = 'qris_api_url';
  static const qrisApiKey = 'qris_api_key';
  static const qrisMerchantId = 'qris_merchant_id';
  static const qrisAdminFee = 'qris_admin_fee';
}

/// Security setting defaults: a fresh install has NO password — the user
/// enables and customizes PIN / pattern / biometric later inside
/// Settings -> Keamanan.
class LockMethods {
  static const pin = 'pin';
  static const pattern = 'pattern';
  static const biometric = 'biometric';
}

class PaymentType {
  static const cash = 'tunai';
  static const kasbon = 'kasbon';
  static const qris = 'qris';
  static const mixed = 'campuran';
}

/// Three-level feature menu (features must NOT be shown all at once).
class LevelMenu {
  static const List<Map<String, dynamic>> levels = [
    {
      'level': 1,
      'title': 'Level 1 - Harian',
      'subtitle': 'Fitur jualan sehari-hari',
      'items': [
        {'icon': 'pos', 'label': 'Kasir', 'route': '/pos'},
        {'icon': 'product', 'label': 'Produk', 'route': '/products'},
        {'icon': 'stock', 'label': 'Stok & Inventori', 'route': '/inventory'},
        {'icon': 'receipt', 'label': 'Transaksi', 'route': '/transactions'},
      ],
    },
    {
      'level': 2,
      'title': 'Level 2 - Pengembangan',
      'subtitle': 'Relasi, biaya dan laporan',
      'items': [
        {'icon': 'people', 'label': 'Pelanggan & Poin', 'route': '/customers'},
        {'icon': 'expense', 'label': 'Pengeluaran', 'route': '/expenses'},
        {'icon': 'report', 'label': 'Laporan & Tutup Buku', 'route': '/reports'},
        {'icon': 'supplier', 'label': 'Supplier & Utang', 'route': '/suppliers'},
      ],
    },
    {
      'level': 3,
      'title': 'Level 3 - Advanced',
      'subtitle': 'AI, multi store, integrasi & keamanan',
      'items': [
        {'icon': 'ai', 'label': 'AI Center (Gemini)', 'route': '/ai'},
        {'icon': 'store', 'label': 'Multi Store', 'route': '/stores'},
        {'icon': 'qris', 'label': 'Integrasi QRIS', 'route': '/settings/qris'},
        {'icon': 'security', 'label': 'Keamanan & Kunci', 'route': '/settings/security'},
        {'icon': 'printer', 'label': 'Print Center', 'route': '/settings/printer'},
        {'icon': 'backup', 'label': 'Backup Center', 'route': '/settings/backup'},
        {'icon': 'info', 'label': 'Tentang & Sponsor', 'route': '/about'},
      ],
    },
  ];
}
