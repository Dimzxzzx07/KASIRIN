# Sponsorship & Branding Placement

Official sponsor: **Pramuka Ambalan Habibie & Ainun — Pangkalan SMK
Tri Dharma 2 Bogor**.

Required placements (all implemented):

| # | Placement | Implementation |
| --- | --- | --- |
| 1 | Splash screen | `features/splash_screen.dart` — `SponsorFooter` under the logo |
| 2 | Lock screen | `features/lock/lock_screen.dart` — compact sponsor footer |
| 3 | Side menu / feature menu | `features/menu/level_menu.dart` — footer bar |
| 4 | About page | `features/about_screen.dart` — premium highlighted card |
| 5 | Receipt watermark | `services/print_service.dart::receiptPdf` — rotated transparent (7% opacity) logo + "SMK TRI DHARMA 2 BOGOR" behind receipt content |
| 6 | Receipt footer line | "Sponsored by …" printed at the bottom of every receipt (PDF & ESC/POS) |
| 7 | All PDF reports | `reportPdf` footer on daily/weekly/monthly reports, closing, ledger, AI reports, coupons, label sheets |

Assets: `assets/images/logo.png` (brand) and
`assets/images/logo_watermark.png` (thin grey watermark variant), both
generated for this project.

Constant source: `lib/core/constants.dart` → `App.sponsorName`,
`App.sponsorBase`, `App.sponsorLine`, `App.watermarkText`.
