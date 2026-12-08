# Changelog

## 1.0.0 (2026-12-09)

Initial public release of KASIRIN.

### Core
- Flutter native app (Android, iOS, Windows, Linux, macOS) with a fully local SQLite database.
- Lock Screen (no email/password login): numeric PIN, 3x3 pattern, biometrics with fallback; Owner Mode vs Simple Cashier Mode; auto-lock on minimize.
- Yellow-brown light theme + matching Dark Mode, responsive phone/tablet/desktop layouts.
- Sponsor identity (Pramuka Ambalan Habibie & Ainun - SMK Tri Dharma 2 Bogor) on splash, lock, drawer, about, receipts and PDF reports including the thin transparent watermark.

### Sales & Inventory
- POS with product grid, multi-criteria search, category filter, camera/USB barcode scan, cart, hold/resume, vouchers.
- Payments: cash (quick amounts), kasbon with mandatory debtor name + installments + overdue reminders, QRIS (Gapura Dana / Midtrans / Order Kuota adapters, gateway-verified, simulation fallback), split payment.
- Product form with internal DB check, Open Food Facts fallback + local caching, EAN-13 generator, expiry tracker (product + batch), price history, consignment.
- Stock opname, low-stock alerts, "sisa 1" 5x "tit" alarm with silencer.
- Suppliers: price comparison with cheapest recommendation, PO lifecycle, supplier debts with due dates, consignment settlement.
- Customer CRM with loyalty points, purchase history, preferences.

### Finance & Reports
- Automatic double-entry general ledger, cash reconciliation, store/personal wallet separation, omzet targets (daily/weekly/monthly).
- Expenses with wallet assignment, expense categories.
- One-Click Daily Report (PDF, WhatsApp-ready), monthly report, close-store summary.
- Print Center (Bluetooth thermal 58/80 mm, copies, test print), ESC/POS receipts, PDF receipts with watermark + barcode.

### Intelligence
- Gemini AI assistant grounded on the local database with 10 chart types via function calling, Business Advisor, Smart Stock Prediction, Anti-Fraud Monitoring, AI narrative in daily reports.
- Multi-branch support, offline sync queue, backup center (export/import/auto-backup).
- Full audit log of every critical action.
