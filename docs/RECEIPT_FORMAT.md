# Receipt & Report Formats

## Thermal receipt (58 mm / 80 mm, ESC/POS — Android bluetooth)

```
            [KASIRIN LOGO]
             TOKO NAMA
          alamat toko (wrap)
            Telp: 08xx
--------------------------------
No        INV20261209-1234
Tanggal   09 Des 2026 14:32
Kasir     owner
Bayar     QRIS
--------------------------------
Indomie Goreng
2 x 3.500              7.000
Aqua 600ml
1 x 4.000              4.000
--------------------------------
Subtotal              11.000
Diskon                  -1.000
PPN (jika aktif)         ...
Biaya admin QRIS          500   ← only for QRIS/mixed
TOTAL                 10.500
Bayar                 20.000
Kembali                9.500

Cicilan (Kasbon)  Bu Ani       ← kasbon only
Sisa hutang           10.500
Jatuh tempo          23 Des 2026

Poin didapat              +1
--------------------------------
   Terima kasih, sampai jumpa lagi!
   [CODE128 barcode: invoice no]
        INV20261209-1234
 Sponsored by Pramuka Ambalan Habibie & Ainun
        — Pangkalan SMK Tri Dharma 2 Bogor
```

## PDF receipt (all platforms, WhatsApp-ready)

Same layout rendered with the `pdf` package. Behind the content there is a
**thin transparent watermark** (≈7% opacity, rotated): the Ambalan logo plus
the text **"SMK TRI DHARMA 2 BOGOR"**, and the document ends with the
Sponsored-by line.

## Barcode label sheet

A4 grid of labels: product name + EAN-13 barcode + selling price.

## Daily report / closing / ledger / AI reports (A4 PDF)

Header (logo + title + timestamp) → yellow stat cards → optional AI
narrative → detail table → divider → **Sponsored by …** footer.
