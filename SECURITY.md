# Security Policy

## Reporting

Please open a GitHub issue (or contact the repository owner) for anything you
believe is a security problem. Do not include real credentials in reports.

## Credential handling

- **Gemini API key**: entered by the user inside the app (Settings → AI) and
  stored only in `flutter_secure_storage` on the device. It is **never**
  hardcoded in the source, never committed, and only ever sent directly to
  `generativelanguage.googleapis.com`.
- **QRIS gateway keys**: stored in the local SQLite `settings` table on the
  device only; requests go straight to the configured gateway endpoint.
- **GitHub tokens / any other secrets** must never be committed to this
  repository. `.gitignore` blocks `key.properties`, keystores and
  `local.properties`.

## App lock

- PIN / pattern / cashier PIN are stored **salted and SHA-256 hashed** —
  never in plain text.
- Fresh install ships with **no lock enabled** by design; enabling it is an
  explicit owner action in Settings → Keamanan.
- 5 consecutive failed attempts trigger a 30 s cooldown, a security
  notification and an audit-log entry.

## Audit log

Sensitive actions (unlock, lock changes, voids, price changes, PO receiving,
debt payments, backups, AI usage) are recorded in the `audit_logs` table with
user, action, detail and timestamp.
