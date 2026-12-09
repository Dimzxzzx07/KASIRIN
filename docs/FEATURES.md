# Feature Map (Requirements → Implementation)

Level numbering below mirrors the in-app 3-level menu.

## 0. Branding & Sponsorship
| Requirement | Where |
| --- | --- |
| Sponsor "Pramuka Ambalan Habibie & Ainun — Pangkalan SMK Tri Dharma 2 Bogor" | `lib/core/constants.dart` (`App.sponsor*`) |
| Splash screen | `features/splash_screen.dart` |
| Lock screen branding | `features/lock/lock_screen.dart` |
| Side/menu & about page | `features/menu/level_menu.dart`, `features/about_screen.dart` |
| Receipt & PDF watermark | `services/print_service.dart` (transparent watermark `logo_watermark.png` + "SMK TRI DHARMA 2 BOGOR") |
| `Sponsored by ...` footer line | every receipt/report/coupon PDF + ESC/POS receipts |

## 1. Level menu (no all-at-once feature dump)
`features/menu/level_menu.dart` — Level 1: Kasir, Produk, Stok, Transaksi. Level 2: Pelanggan, Pengeluaran, Laporan, Supplier. Level 3: AI, Multi Store, QRIS, Keamanan, Print Center, Backup, About.

## 2. Lock screen (no standard login page)
- Fresh install enters **without password**; lock is optional (Settings → Keamanan).
- PIN pad (4–8 custom digits), 3×3 pattern (custom, ≥4 dots), biometric (`local_auth`) with PIN/pattern fallback.
- Owner vs cashier mode (separate cashier PIN; cashier cannot see cost/profit, cannot void/edit/delete).
- Full audit log (`audit_logs` table) — who, when, what.
- Files: `services/auth_service.dart`, `features/lock/lock_screen.dart`, `features/settings/security_settings_screen.dart`.

## 3. Command Center
`features/home/home_screen.dart` — realtime stats, global search (`services/global_search.dart`: products/customers/invoices/transactions/suppliers), notification center (low stock, expiry, kasbon overdue, supplier debts, security, backups), dark-mode toggle, backup entry, manual "Kunci Sekarang".

## 4. Products & Inventory
- Multi-condition search by name/barcode/category → `features/products/product_list_screen.dart`.
- Add product with `mobile_scanner` scan → **local SQLite first** → **Open Food Facts fallback** (name + image URL cached) → `product_form_screen.dart`.
- Barcode generator (EAN-13 style with checksum) → `core/utils.dart::nextBarcode`.
- Purchase Orders draft → dipesan → sebagian → selesai; receiving adds stock and auto-creates supplier debt on credit terms → `features/products/po_screen.dart`, `repo_ext.dart::receivePO`.
- Stock Opname with auto diff + reason → `features/products/opname_screen.dart`.
- Expiry tracking + alerts → `repo.dart::expiring`, `inventory_screen.dart`.
- Price change history → `price_changes` table + UI.
- Konsinyasi (consignment): `is_consignment` flag, per-supplier stock, sold-value payable, settle action → `features/products/consignment_screen.dart`.

## 5. Suppliers
Profiles, credit terms with due alerts, cross-supplier comparison (cheapest + % diff) → `features/suppliers/supplier_screen.dart`, `repo_ext.dart::comparePrices`.

## 6. Home & Transactions (POS)
- Product list w/ image/price/stock/category chips/live search/scan → `features/pos/pos_screen.dart`.
- Cart with repeat-tap qty, **Hold Transaction**, promo/coupon with minimum-purchase rules, printable coupons → `_CartSheet`, `hold_screen.dart`, `promo_screen.dart`.
- Payments in `features/pos/payment_screen.dart`:
  - **Tunai**: quick amount keys + change.
  - **Kasbon**: debtor name REQUIRED; stores name/amount/date/time; installments via `payKasbon`; overdue reminders (`overdueKasbon` + notifications).
  - **QRIS**: Gapura Dana / Midtrans / Order Kuota; status from gateway webhook/polling (`qris_service.dart`), admin fee included in the receipt; clearly labelled demo mode when unconfigured.
  - **Campuran**: cash portion + QRIS portion.
- Low-stock alert: after sale, products at/below minimum (esp. stock = 1) trigger the loud "tit" sound ×5 (`sound_service.dart`), mutable in settings.

## 7. Customer CRM
`features/customers/customers_screen.dart` — history, visit frequency, total spend, favourites, loyalty points (rate configurable).

## 8. Print Center & receipts
- Bluetooth thermal 58/80 mm, copies, test print (ESC/POS via `esc_pos_utils_plus` + `print_bluetooth_thermal`, Android).
- PDF receipts shareable to WhatsApp; **thin transparent watermark** (Ambalan logo + "SMK TRI DHARMA 2 BOGOR") behind content; barcode of the invoice number.
- Receipt layout exactly as specified: Logo → store address → invoice no → date/time/cashier/payment → items → Total → PPN → admin fee → Bayar/Kembali → Cicilan (kasbon) → Poin → thanks → barcode → watermark → Sponsored-by line.
- Barcode label sheets (A4 grid).

## 9. Closing & finance
- One-tap daily closing + PDF to WhatsApp → `features/reports/closing_screen.dart`.
- Cash reconciliation (expected vs counted + diff) stored in `daily_closings`.
- Automatic general ledger → `features/reports/ledger_screen.dart`, `repo_ext.dart::ledger`.
- Public/private expense separation → `expenses.is_private`, honoured in ledger & closing.
- Daily/weekly/monthly targets with achievement % → settings + reports screen.

## 10. Gemini AI & multi-store
- API key in local secure storage (never hardcoded) → `features/settings/ai_settings_screen.dart`.
- AI reads real SQLite data through `query_data` tool; `generate_chart` renders **10 chart types** (bar/line/pie/donut/area/stacked_bar/horizontal_bar/scatter/radar/combo) → `services/ai_service.dart`, `widgets/charts.dart`, gallery at `/ai/charts`.
- Business advisor chat, smart restock forecast (`restockForecast`), fraud monitoring (`fraudScan`), AI narrative daily/monthly reports (PDF).
- Multi-store: `stores` table, active switch, per-store transactions → `features/settings/store_screen.dart`.
