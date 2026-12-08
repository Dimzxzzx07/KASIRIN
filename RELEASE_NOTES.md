# KASIRIN v1.0.0

Smart POS & Warung Management - native Flutter app for Android, iOS, Windows, Linux and macOS.
All data stays in local SQLite on the owner's device (offline-first).

Sponsored by **Pramuka Ambalan Habibie & Ainun - Pangkalan SMK Tri Dharma 2 Bogor**.

## Downloads

| File | Platform | Notes |
| --- | --- | --- |
| `KASIRIN-android.apk` | Android 6.0+ (arm64/armeabi/x64) | Install directly (allow unknown sources). |
| `Kasirin-windows.zip` | Windows 10/11 x64 | Extract and run `kasirin.exe`. |
| `Kasirin-linux.tar.gz` | Linux x64 (GTK 3) | Extract, `chmod +x kasirin`, run. |
| `Kasirin-macos.zip` | macOS (Apple Silicon / Intel) | Extract; right-click > Open to bypass Gatekeeper (unsigned). |
| `Kasirin-ios-unsigned.zip` | iOS | Built **unsigned** (no Apple developer account in CI). Sideload via AltStore/Sideloadly or sign with your own team in Xcode. |

## First run

- Lock screen default PIN: Owner `123456`, Cashier `111111` (change them in Keamanan).
- The database is seeded with demo products, suppliers, customers, promos and one overdue kasbon so you can try every screen immediately.
- Optional: paste your Gemini API key in Integrasi API to enable the AI assistant and its 10 chart types.
- Optional: configure a QRIS gateway (Gapura Dana / Midtrans / Order Kuota) in Integrasi API; without keys the QRIS flow runs in a clearly labelled simulation mode.

## Highlights

- Lock screen instead of a login page (PIN / pattern / biometrics), Owner vs Simple Cashier mode, full audit log.
- Command Center with live stats, targets progress, notifications and critical stock.
- Cashier: search/scan products, cart, hold transactions, cash/kasbon/QRIS/split payments, thermal Bluetooth printing and PDF receipts with the sponsor watermark.
- Products: barcode scan with internal-DB-first lookup and Open Food Facts fallback, EAN-13 generator, expiry tracking, price history, consignment.
- Suppliers: price comparison, purchase orders (draft -> ordered -> partial -> done), supplier debts with due-date reminders, consignment settlement.
- Finance: automatic general ledger, cash reconciliation, store-vs-personal wallets, omzet targets, expenses.
- One-Click Daily Report PDF, monthly report, close-store summary.
- Backup center: export/import the SQLite file, automatic daily local backups.
