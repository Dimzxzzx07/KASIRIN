# Security

## Lock screen (no login page)
KASIRIN does not have an email/password login. The app opens directly on the Lock Screen:

- Numeric **PIN** (SHA-256 hashed with an app-specific salt, stored in the local `users` table).
- **3x3 pattern** (stored as the exact point sequence; hashed comparison supported).
- **Biometrics** (fingerprint / Face ID) via `local_auth`, with automatic fallback to PIN/pattern. Device support is detected; desktops simply hide the option.
- Wrong attempts escalate a temporary lockout (n x 2 seconds after 3 failures) and are written to the audit log.
- The app auto-locks when minimized (toggleable in Settings).

## Owner mode vs Simple Cashier mode
- **Owner**: full access (reports, profit, capital prices, supplier price comparison, settings, void transactions, user management).
- **Cashier**: only POS-related actions (sell, search/scan, cart, hold, payment, receipt). Capital prices and financial screens are hidden; transaction history is read-only (void is owner-only and is enforced again inside `TransactionProvider.voidSale`).

## Audit log
Every critical action is stored with user, role, action and exact timestamp: unlock/failed unlock, sales, voids (with stock restoration), product add/edit/delete, price changes, stock adjustments (with reason), expenses, kasbon payments, PO create/order/receive/pay, promo changes, target changes, wallet transfers, reconciliations, report sharing, backup/restore, close-store.

## Data storage
- The whole database is a single SQLite file in the OS application-support directory. Nothing leaves the device except:
  - explicit exports/backups (user-initiated share),
  - the optional sync endpoint the owner configures,
  - gateway/QRIS API calls when configured,
  - Open Food Facts lookups when scanning an unknown barcode,
  - Gemini API calls when the AI is used.
- Credentials (gateway API keys, Gemini key) are stored in the local settings/secure storage of the device and are **never** hardcoded in the source or committed to the repository.
- PINs are hashed; patterns are stored device-locally; there is no account system.

## Anti-fraud heuristics
`analytics_service.fraudSignals()` flags: repeated voids per cashier, cash reconciliation differences >= Rp20.000, manual discounts > 30% of subtotal, frequent stock adjustments, and transactions between 23:00-05:00. Signals appear in the notification center and the AI Insight tab.

## Backups
- Automatic daily local backup (last 7 kept) when enabled.
- Manual export shares the `.db` file (WhatsApp/Drive); import replaces the database after a confirmation. Restores should be done with the app closed and restarted afterwards.
