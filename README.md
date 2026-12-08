# KASIRIN - Smart POS & Warung Management

KASIRIN is a complete, offline-first Point of Sale (POS) and warung (small shop) management application built with **Flutter** as a **native app** for **Android, iOS, Windows, Linux and macOS** - not a PWA, not a web app.

All primary data is stored locally in **SQLite** inside the owner's device memory/storage, so the cashier can keep selling even with **no internet connection**.

> **Sponsored by Pramuka Ambalan Habibie & Ainun - Pangkalan SMK Tri Dharma 2 Bogor**
> The sponsor identity appears on the Splash Screen, Lock Screen, Sidebar/Drawer, About page, receipts (as a thin invisible watermark) and on every generated PDF report.

---

## Highlights

| Area | Features |
| --- | --- |
| **Security** | Lock Screen instead of a login page: numeric PIN, 3x3 pattern and biometrics (fingerprint / Face ID) with automatic fallback. Owner Mode vs Simple Cashier Mode. Full audit log (who did what, when - date and exact time). |
| **Command Center** | Live store monitoring, notification center, critical stock, omzet targets with percentage progress, latest transactions, quick actions. |
| **Tiered menus** | Level 1 (Main): Kasir, Produk, Stok, Transaksi. Level 2 (Additional): Pelanggan, Pengeluaran, Laporan, Supplier. Level 3 (Advanced): AI, Multi Cabang, Integrasi API, Keamanan/Audit, Rekonsiliasi Kas, Buku Besar, Promo/Voucher, Print Center, Backup. The cashier never gets overwhelmed. |
| **POS** | Product grid with photos/prices/stock, multi-criteria search (name, barcode prefix like `899...`, category, keyword), category filter, quick scan (camera via `mobile_scanner` or USB scanner/manual), cart with +/-, hold & resume transactions, discount & voucher. |
| **Payments** | Cash with quick-amount buttons (uang pas, 20rb/50rb/100rb) and change calculation; Kasbon (debt book) that **requires the debtor name** with due dates and installment payments + automatic overdue reminders; QRIS via **Gapura Dana / Midtrans / Order Kuota** adapters with **gateway-verified status** (webhook-ready; clear SIMULATION mode when no credentials); Split Payment (Cash + QRIS in one transaction). |
| **Products** | Add-product flow checks the internal SQLite database and shared master data first, then falls back automatically to the public **Open Food Facts** API and caches the result locally; automatic in-store EAN-13 barcode generator; expiry date tracker (per product and per batch); price history (every capital/sell change with user + timestamp); consignment stock separation. |
| **Inventory** | Stock opname (physical vs system with auto difference + audited reasons), low/out-of-stock alerts, "sisa 1" alarm that plays the 5x "tit" sound at loud volume (silence button included), stock value for owners. |
| **Suppliers** | Supplier master data, **inter-supplier price comparison with cheapest recommendation and price deltas**, purchase history, supplier debts with due dates and reminders, Purchase Orders (draft -> ordered -> partially received -> done) that convert into stock, consignment settlement per supplier. |
| **Customers** | CRM with purchase history, shopping frequency, accumulated spend, product preferences and **loyalty points** earned per transaction. |
| **Finance** | Automatic double-entry **general ledger (Buku Besar)**, **cash reconciliation** (system vs physical drawer with differences recorded), store-vs-personal wallet separation, daily/weekly/monthly **omzet targets**, expense tracking with categories. |
| **Reports** | Daily recap (omzet, profit, transactions, expenses), **One-Click Daily Report** as a PDF ready to share to WhatsApp, monthly PDF report, best-seller tables, payment-mix breakdown. |
| **Printing** | Print Center for Bluetooth thermal printers (paper size 58/80 mm, copies, test print), ESC/POS receipt generation, and soft-file PDF receipts with the thin transparent **sponsor watermark** (Ambalan logo + "SMK TRI DHARMA 2 BOGOR") stacked under the transaction text plus the sponsor line at the bottom. |
| **AI (Gemini)** | Gemini-powered assistant that reads the actual SQLite data (function calling / tool calling). Generates **10 chart types** on demand (bar, line, pie, donut, area, stacked bar, horizontal bar, scatter, radar, combo bar-line) rendered with fl_chart. Business Advisor, Smart Stock Prediction (velocity-based days-to-stockout), Anti-Fraud Monitoring heuristics, and AI narrative inside the daily PDF report. The API key is stored in local app settings - **never hardcoded**. |
| **Offline & Sync** | 100% local SQLite; offline queue flushes when connectivity returns (configurable endpoint in Integrations). |
| **Multi branch** | Branches managed in one ecosystem; products/transactions/expenses tagged per branch with an active-branch switch. |
| **Backup** | Export/import the SQLite database file (share to WhatsApp/Drive), automatic daily local backups (last 7 kept), restore flow. |

The UI is in **Bahasa Indonesia** (target users); documentation (this README and docs/) is in **English** as required.

---

## Getting started (from source)

```bash
git clone <this repository>
cd kasirin
flutter pub get
dart run flutter_launcher_icons   # optional: regenerate icons
```

### Run / build per platform

```bash
# Android
flutter build apk --release          # build/app/outputs/flutter-apk/app-release.apk

# iOS (requires macOS + Xcode; sign with your own Apple team)
flutter build ios --release --no-codesign

# Windows (requires Visual Studio Desktop workload)
flutter build windows --release

# Linux (requires ninja, GTK 3 dev headers)
flutter build linux --release

# macOS (requires Xcode)
flutter build macos --release
```

Ready-made binaries for all targets are attached automatically to every GitHub Release via the CI workflow (`.github/workflows/release.yml`).

### Default lock credentials

| Profile | PIN | Pattern |
| --- | --- | --- |
| Pemilik (Owner) | `123456` | Z-shape (0-1-2-4-6-7-8) |
| Kasir (Cashier) | `111111` | L-shape (0-3-6-7-8) |

Change them in **Keamanan & Audit Log** right after the first run. The demo seed also ships with 14 sample products, 3 suppliers (with comparable prices), customers, promos and one overdue kasbon so every screen has data immediately.

---

## QRIS payment gateways

The gateway adapters live in `lib/core/services/payment_gateway_service.dart`:

- **Midtrans**: direct `POST /v2/charge` (QRIS acquirer) + `GET /v2/{order_id}/status` polling. Configure the server key in Integrations.
- **Gapura Dana / Order Kuota**: generic JSON adapters (`/qris/create`, `/qris/status`). Adjust the paths to your merchant contract.
- Payment is only marked as paid when the gateway **verifies** the transaction (status polling; webhook ingestion is delegated to a companion backend - point the sync endpoint in Integrations at it).
- Without credentials the app runs a **clearly labelled SIMULATION mode** (QR payload generated locally, manual confirm) so cashiers can still practice; the receipt notes it.
- Admin fees configured per gateway are automatically added to the total and printed on the receipt.

## Gemini AI

1. Get an API key from Google AI Studio.
2. Open **Integrasi API -> Gemini AI**, paste the key (stored locally via app settings; never committed to the repository), optionally change the model (default `gemini-2.0-flash`).
3. Ask for data-grounded answers or charts; the assistant calls the `render_chart` tool with one of 10 chart types and the app renders it with fl_chart.

## Architecture

```
lib/
  core/
    constants/       sponsor identity, categories, payment methods
    theme/           yellow-brown light + dark themes
    database/        SQLite schema (~25 tables) + demo seed
    models/          all domain models
    services/        analytics, audit, auth, backup, gemini, ledger,
                     notifications, payment gateways, print (ESC/POS),
                     reports (PDF), sync, Open Food Facts, sound alarm
  providers/         ChangeNotifier state per domain
  widgets/           shared widgets + AI chart renderer (10 types)
  screens/           splash, lock, shell, command center, global search,
                     notifications, POS suite, products, stock, transactions,
                     customers, expenses, reports, suppliers, AI, branch,
                     integrations, security, finance, promo, print center,
                     backup, settings, close-store
```

Database schema and seed: `lib/core/database/database_helper.dart`.
Analytics engine (command center stats, AI context, predictions, fraud signals): `lib/core/services/analytics_service.dart`.

## Documentation

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) - modules and data flow
- [docs/SECURITY.md](docs/SECURITY.md) - lock screen, roles, audit, data storage
- [docs/RELEASE.md](docs/RELEASE.md) - how the multi-platform release pipeline works
- [CHANGELOG.md](CHANGELOG.md)

## Sponsor identity

Everything branded in this app is officially sponsored by:

**Pramuka Ambalan Habibie & Ainun - Pangkalan SMK Tri Dharma 2 Bogor**

The identity is present on the Splash Screen, Lock Screen, Navigation Drawer, About page, receipts (thin transparent watermark + footer line) and all PDF reports.

## License

MIT - see [LICENSE](LICENSE).
