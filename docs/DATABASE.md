# Database Schema (local SQLite, file `kasirin.db`)

All data lives on-device. Desktop platforms use `sqflite_common_ffi`
(sqlite3); mobile uses `sqflite`. Created and seeded in `lib/data/database.dart`.

| Table | Purpose / key columns |
| --- | --- |
| `settings` | key/value app config (theme, tax %, point rate, targets, QRIS config, lock flags) |
| `stores` | multi-store: name, address, phone, `is_active` |
| `categories` | product categories |
| `products` | barcode (unique), name, category, cost_price, sell_price, stock, min_stock, unit, image_url, supplier_id, `is_consignment`, expiry_date, expiry_alert_days |
| `price_changes` | product price history (old/new sell & cost, timestamp) |
| `customers` | CRM: name, phone, points, total_spent, visit_count, last_visit |
| `transactions` | invoice_no (unique), store_id, cashier, customer_id, subtotal, discount, tax, admin_fee, total, payment_type (tunai/kasbon/qris/campuran), paid, change_amount, qris_status, status (ok/void) |
| `transaction_items` | per-item snapshot: product_id, name, qty, price, cost, subtotal |
| `holds` | Hold Transaction: label, items JSON, promo, discount |
| `kasbon` | credit sales: transaction_id, name, phone, amount, paid_amount, due_date, status |
| `kasbon_payments` | installment records |
| `promos` | code, type (percent/nominal), value, min_purchase, active |
| `expenses` | category, description, amount, `is_private` (public/private split) |
| `suppliers` | name, phone, address, term_days (credit terms) |
| `supplier_debts` | supplier_id, ref (PO-… / KONS-SETTLE-…), amount, paid_amount, due_date, status |
| `purchase_orders` | po_no, supplier_id, status (draft/dipesan/sebagian/selesai), total, expected_at |
| `po_items` | product, qty, qty_received, cost |
| `stock_opnames` | code, status (open/closed), note |
| `stock_opname_items` | product, system_stock, actual_stock, diff, reason |
| `stock_movements` | audit trail of stock: type (in/out/opname/…), qty, ref |
| `audit_logs` | user, action, detail, timestamp — who did what, when |
| `notifications` | type, title, body, is_read |
| `daily_closings` | date, revenue, cash/qris/kasbon/expense totals, profit, expected_cash, counted_cash, cash_diff, note |

## Backup format

`BackupService` exports every table above into one JSON file
(`format: kasirin-backup-v1`) and restores by wiping + reinserting — the
file can be shared to WhatsApp/Drive/email for off-device safekeeping.
