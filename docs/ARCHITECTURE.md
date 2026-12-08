# Architecture

KASIRIN is a local-first Flutter application. Every feature works against a local SQLite database stored in the application-support directory of the device (`kasirin.db`). No server is required for daily operations.

## Layers

```
UI (screens/ + widgets/)
        |
providers/  (ChangeNotifier per domain: product, cart, transaction,
             customer, supplier, expense, finance, notification, audit,
             promo, ai, auth, branch, settings, theme)
        |
core/services/  (business logic + integrations)
        |
core/database/  (SQLite via sqflite on mobile, sqflite_common_ffi on desktop)
```

### core/database
- `database_helper.dart` creates ~25 tables (products, transactions, transactionItems, customers, debts, debtPayments, suppliers, supplierPrices, purchaseOrders(+Items), consignmentDues, expenses, promos, ledgerEntries, cashReconciliations, wallets, targets, auditLogs, notifications, syncQueue, batches, aiMessages, masterProducts, users, settings, branches, heldTransactions, priceHistory) and seeds demo data on first run.

### core/services
- `analytics_service.dart` - the aggregation engine used by the Command Center, reports, AI context builder (`buildAiContext`), stock predictions (velocity-based) and anti-fraud heuristics.
- `ledger_service.dart` - automatic double-entry bookkeeping (Kas Toko, Bank/QRIS, Piutang Pelanggan, Utang Supplier, Penjualan, Beban Operasional, Setoran Konsinyasi). Sales, expenses, kasbon payments, PO payments, consignment settlements and cash reconciliations all write entries here.
- `gemini_service.dart` - REST client for `generativelanguage.googleapis.com` with `systemInstruction` + `tools` (the `render_chart` function declaration). Parses `functionCall` parts into a `ChartSpec`. Key/model stored in the settings table.
- `chart_spec.dart` + `widgets/ai_chart_view.dart` - the AI chart contract (type, labels, series, points, summary) and the renderer for 10 chart types using fl_chart (bar, line, pie, donut, area, stackedBar, horizontalBar, scatter, radar, comboBarLine).
- `payment_gateway_service.dart` - QRIS adapters (Midtrans direct API; Gapura Dana / Order Kuota generic adapters), status verification polling, admin-fee handling and a labelled simulation mode.
- `print_service.dart` - ESC/POS generation with `esc_pos_utils_plus` (58/80 mm, receipt in the sponsor format, voucher coupons) and Bluetooth transport via `print_bluetooth_thermal` (Android).
- `report_service.dart` - PDF pipeline with the `pdf` package: receipts (thin transparent watermark + barcode + sponsor footer), one-click daily report, monthly report, vouchers. Shared via `share_plus` / `printing`.
- `sync_service.dart` - offline-first queue (`syncQueue` table) flushed when connectivity returns, optional endpoint POST.
- `backup_service.dart` - export/import of the SQLite file, automatic daily backups (7 newest kept).
- `notification_service.dart` - stock/expiry/debt/supplier/sync/security checks feeding the in-app notification center; `sound_alert_service.dart` plays the 5-beep "tit" alarm when a product reaches exactly 1 unit.

### State flow example: a cash sale
1. POS screen adds products to `CartProvider`.
2. `PaymentSheet` collects the payment (cash quick amounts, kasbon name + due date, QRIS verification, split portions).
3. `CartProvider.checkout` runs the pipeline in one transaction-ish sequence: validate stock -> write `transactions` + `transactionItems` -> decrement stock (flagging "sisa 1") -> consignment dues -> customer loyalty -> kasbon record -> voucher usage -> ledger entries -> sync queue -> audit log -> notifications + sound alarm.
4. `ReceiptScreen` previews the receipt (watermark overlay) and offers ESC/POS printing or PDF sharing.

## Theming
`core/theme/app_theme.dart` builds the Material 3 `ColorScheme` for both the light (cream `#FFFDF7`, coffee brown `#5D4037`/`#4E342E`, golden yellow `#FBC02D`/`#F9A825`, soft yellow cards `#FFF8E1`) and dark (`#17100D` background, warm brown surfaces, same yellow accents) modes. `KP.of(context)` gives widgets the palette for the current brightness.

## Roles
`AuthProvider` loads users from the `users` table. The drawer/navigation shell filters destinations by role: the cashier only sees POS, product search (capital prices hidden), transaction history (read-only) and customers; owner-only screens are guarded in the UI and re-checked in providers (e.g. voiding a sale).
