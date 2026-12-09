import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/app_state.dart';
import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../services/qris_service.dart';
import '../../services/sound_service.dart';
import '../../widgets/common.dart';
import 'receipt_screen.dart';

/// Checkout with 4 payment methods:
/// 1. Tunai (cash with quick amount keys + change)
/// 2. Kasbon (REQUIRES debtor name; installment-capable)
/// 3. QRIS (Gapura Dana / Midtrans / Order Kuota - gateway webhook/status
///    is the source of truth; admin fee is included in the receipt)
/// 4. Campuran (cash + QRIS)
class PaymentScreen extends StatefulWidget {
  final List<CartItem> cart;
  final double discount;
  final String? promoCode;
  const PaymentScreen({super.key, required this.cart, required this.discount, this.promoCode});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _method = PaymentType.cash;
  double _subtotal = 0;
  double _tax = 0;
  double _adminFee = 0;
  double _paid = 0;
  double _qrisPortion = 0;
  int _taxPct = 0;

  // kasbon
  final _kasbonName = TextEditingController();
  final _kasbonPhone = TextEditingController();
  DateTime? _kasbonDue;

  // customer
  final _custName = TextEditingController();

  // qris
  Map<String, dynamic>? _qrisIntent;
  bool _qrisPaid = false;
  bool _polling = false;

  bool _completing = false;

  double get _totalBeforeTax => (_subtotal - widget.discount).clamp(0, double.infinity).toDouble();
  double get _grandTotal => (_totalBeforeTax + _tax + (_method == PaymentType.qris || _method == PaymentType.mixed ? _adminFee : 0));
  double get _change => (_paid - (_method == PaymentType.mixed ? _qrisPortion : _grandTotal)).clamp(0, double.infinity).toDouble();

  @override
  void initState() {
    super.initState();
    _subtotal = widget.cart.fold<double>(0, (s, c) => s + c.subtotal);
    _initTax();
  }

  Future<void> _initTax() async {
    _taxPct = await R.i.getInt(SK.taxPercent, 0);
    _tax = _totalBeforeTax * _taxPct / 100;
    final fee = await QrisService.adminFee();
    if (mounted) {
      setState(() {
      _adminFee = fee;
      _tax = _totalBeforeTax * _taxPct / 100;
    });
    }
  }

  Future<void> _startQris() async {
    final intent = await QrisService.createIntent(invoiceNo: genInvoice(), amount: _grandTotal - (_method == PaymentType.mixed ? _qrisPortion : 0));
    setState(() => _qrisIntent = intent);
    if (intent['mode'] == 'live') _poll();
  }

  Future<void> _poll() async {
    if (_polling || _qrisPaid) return;
    _polling = true;
    while (mounted && !_qrisPaid && _qrisIntent != null) {
      final paid = await QrisService.checkPaid(_qrisIntent!['ref'] as String? ?? '');
      if (paid) {
        if (mounted) setState(() => _qrisPaid = true);
        break;
      }
      await Future.delayed(const Duration(seconds: 3));
    }
    _polling = false;
  }

  List<double> _quickAmounts() {
    final t = _grandTotal;
    final list = <double>[t];
    final rounds = [5000, 10000, 20000, 50000, 100000];
    for (final r in rounds) {
      final v = ((t + r - 1) ~/ r) * r;
      if (v > t && !list.contains(v.toDouble())) list.add(v.toDouble());
    }
    list.add(((t ~/ 50000) + 1) * 50000.0);
    return list.where((v) => v >= t).toList()..sort();
  }

  Future<void> _complete() async {
    if (_completing) return;
    final user = context.read<AppState>().role;
    double paidAmount;
    switch (_method) {
      case PaymentType.cash:
        if (_paid < _grandTotal) {
          toast(context, 'Uang bayar kurang dari total');
          return;
        }
        paidAmount = _paid;
        break;
      case PaymentType.kasbon:
        if (_kasbonName.text.trim().isEmpty) {
          toast(context, 'WAJIB isi nama penerima kasbon!');
          return;
        }
        paidAmount = 0;
        break;
      case PaymentType.qris:
        if (_qrisIntent == null) {
          toast(context, 'Buat QRIS dulu');
          return;
        }
        // Live mode: only gateway status (webhook/poll) confirms payment.
        final cfg = await QrisService.config();
        if (cfg['api_url']!.startsWith('http')) {
          if (!_qrisPaid) {
            if (!mounted) return;
            toast(context, 'Menunggu konfirmasi pembayaran dari gateway...');
            return;
          }
        }
        paidAmount = _grandTotal;
        break;
      case PaymentType.mixed:
        if (_qrisPortion <= 0 || _qrisPortion >= _grandTotal) {
          toast(context, 'Porsi QRIS harus di antara 0 dan total');
          return;
        }
        if (_qrisIntent == null || !_qrisPaid) {
          toast(context, 'Bagian QRIS belum terbayar');
          return;
        }
        if (_paid + _qrisPortion < _grandTotal) {
          toast(context, 'Bagian tunai kurang');
          return;
        }
        paidAmount = _paid;
        break;
      default:
        return;
    }
    setState(() => _completing = true);

    // Optional customer: create/lookup by name for loyalty points.
    int? customerId;
    if (_custName.text.trim().isNotEmpty) {
      var c = await R.i.customerByName(_custName.text.trim());
      c ??= Customer(name: _custName.text.trim());
      customerId = await R.i.saveCustomer(c);
    }
    Kasbon? kasbon;
    if (_method == PaymentType.kasbon) {
      var c = await R.i.customerByName(_kasbonName.text.trim());
      c ??= Customer(name: _kasbonName.text.trim(), phone: _kasbonPhone.text.trim());
      customerId = await R.i.saveCustomer(c);
      kasbon = Kasbon(
        name: _kasbonName.text.trim(),
        phone: _kasbonPhone.text.trim(),
        amount: _grandTotal,
        dueDate: _kasbonDue != null ? dateKey(_kasbonDue!) : null,
      );
    }

    final res = await R.i.createTransaction(
      user: user,
      cart: widget.cart,
      kasbon: kasbon,
      txn: Txn(
        invoiceNo: genInvoice(),
        storeId: (await R.i.activeStore())?.id ?? 1,
        cashier: user,
        customerId: customerId,
        subtotal: _subtotal,
        discount: widget.discount,
        tax: _tax,
        adminFee: (_method == PaymentType.qris || _method == PaymentType.mixed) ? _adminFee : 0,
        total: _grandTotal,
        paymentType: _method,
        paid: paidAmount,
        changeAmount: _method == PaymentType.cash ? _change : (_method == PaymentType.mixed ? _change : 0),
        qrisStatus: (_method == PaymentType.qris || _method == PaymentType.mixed) ? 'paid' : null,
        note: widget.promoCode,
      ),
    );

    // Low stock alert: loud "tit" 5x (can be disabled in settings).
    final lows = (res['low'] as List?) ?? [];
    if (lows.isNotEmpty && await R.i.getBool(SK.alertSound, true)) {
      SoundService.playTit(times: 5);
    }

    if (!mounted) return;
    final txnId = res['id'] as int;
    final txn = await R.i.txnById(txnId);
    final items = await R.i.txnItems(txnId);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ReceiptScreen(txn: txn!, items: items, kasbonName: kasbon?.name, kasbonRemaining: kasbon?.remaining, kasbonDue: kasbon?.dueDate),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: Theme.of(context).brightness == Brightness.dark ? null : const Color(0xFFFFF8E1),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('TOTAL TAGIHAN', style: TextStyle(fontSize: 11, letterSpacing: 1)),
                Text(rp(_grandTotal), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                Text('Subtotal ${rp(_subtotal)} - Diskon ${rp(widget.discount)}${_taxPct > 0 ? ' + PPN $_taxPct%' : ''}', style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: PaymentType.cash, icon: Icon(Icons.payments_outlined), label: Text('Tunai')),
              ButtonSegment(value: PaymentType.kasbon, icon: Icon(Icons.credit_score), label: Text('Kasbon')),
              ButtonSegment(value: PaymentType.qris, icon: Icon(Icons.qr_code_2), label: Text('QRIS')),
              ButtonSegment(value: PaymentType.mixed, icon: Icon(Icons.call_merge), label: Text('Campuran')),
            ],
            selected: {_method},
            onSelectionChanged: (s) => setState(() {
              _method = s.first;
              _paid = 0;
              _qrisIntent = null;
              _qrisPaid = false;
            }),
          ),
          const SizedBox(height: 14),
          if (_method == PaymentType.cash) ...[
            Text('Uang diterima', style: const TextStyle(fontWeight: FontWeight.w700)),
            TextField(
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(prefixText: 'Rp ', hintText: '0'),
              onChanged: (v) => setState(() => _paid = double.tryParse(v) ?? 0),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _quickAmounts().map((v) => OutlinedButton(
                    onPressed: () => setState(() => _paid = v),
                    child: Text(numId(v)),
                  )).toList(),
            ),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Kembalian', style: TextStyle(fontWeight: FontWeight.w600)),
              Text(rp(_change), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF2E7D32))),
            ]),
          ],
          if (_method == PaymentType.kasbon) ...[
            const Text('Data penerima kasbon (WAJIB)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: _kasbonName,
              decoration: const InputDecoration(labelText: 'Nama *', prefixIcon: Icon(Icons.person_outline)),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _kasbonPhone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'No. HP (opsional)', prefixIcon: Icon(Icons.phone_outlined)),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: Text(_kasbonDue == null ? 'Jatuh tempo (opsional)' : 'Jatuh tempo: ${fmtDate(_kasbonDue!)}'),
              trailing: TextButton(onPressed: () async {
                final d = await showDatePicker(context: context, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                if (d != null) setState(() => _kasbonDue = d);
              }, child: const Text('Pilih')),
            ),
            const Text('Tersimpan: nama, jumlah, tanggal & waktu. Mendukung cicilan dan pengingat otomatis saat jatuh tempo.', style: TextStyle(fontSize: 11.5)),
          ],
          if (_method == PaymentType.qris) ...[
            if (_qrisIntent == null)
              Center(child: FilledButton.icon(onPressed: _startQris, icon: const Icon(Icons.qr_code_2), label: const Text('Buat QRIS')))
            else ...[
              Center(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: QrImageView(data: _qrisIntent!['qr_string'] as String? ?? '', size: 210, backgroundColor: Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: BadgePill(
                  _qrisIntent!['mode'] == 'demo' ? 'MODE DEMO - gateway belum dikonfigurasi' : (_qrisPaid ? 'LUNAS (terverifikasi gateway)' : 'MENUNGGU PEMBAYARAN...'),
                  color: _qrisIntent!['mode'] == 'demo' ? const Color(0xFFF9A825) : (_qrisPaid ? const Color(0xFF2E7D32) : const Color(0xFF1565C0)),
                ),
              ),
              if (_qrisIntent!['mode'] == 'demo') ...[
                const SizedBox(height: 8),
                Text('${_qrisIntent!['message']}', style: const TextStyle(fontSize: 11), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Center(child: OutlinedButton(onPressed: () => setState(() => _qrisPaid = true), child: const Text('Simulasi Bayar (Demo)'))),
              ],
            ],
            if (_adminFee > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Biaya admin gateway ${rp(_adminFee)} ikut dicetak di struk.', style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor)),
              ),
          ],
          if (_method == PaymentType.mixed) ...[
            Text('Bagian QRIS', style: const TextStyle(fontWeight: FontWeight.w700)),
            TextField(
              keyboardType: TextInputType.number,
              decoration: InputDecoration(prefixText: 'Rp ', hintText: '0 (sisanya tunai ${rp(_grandTotal)})'),
              onChanged: (v) => setState(() {
                _qrisPortion = (double.tryParse(v) ?? 0).clamp(0, _grandTotal).toDouble();
              }),
            ),
            const SizedBox(height: 8),
            if (_qrisIntent == null)
              Center(child: FilledButton.icon(onPressed: _startQris, icon: const Icon(Icons.qr_code_2), label: Text('Buat QRIS ${rp(_qrisPortion)}')))
            else ...[
              Center(child: QrImageView(data: _qrisIntent!['qr_string'] as String? ?? '', size: 180, backgroundColor: Colors.white)),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                BadgePill(_qrisPaid ? 'QRIS LUNAS' : 'MENUNGGU...', color: _qrisPaid ? const Color(0xFF2E7D32) : const Color(0xFF1565C0)),
                if (_qrisIntent!['mode'] == 'demo') TextButton(onPressed: () => setState(() => _qrisPaid = true), child: const Text('Simulasi Bayar')),
              ]),
            ],
            const SizedBox(height: 8),
            Text('Bagian tunai', style: const TextStyle(fontWeight: FontWeight.w700)),
            TextField(
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(prefixText: 'Rp ', hintText: '0'),
              onChanged: (v) => setState(() => _paid = double.tryParse(v) ?? 0),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Kembalian'),
              Text(rp(_change), style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _custName,
            decoration: const InputDecoration(hintText: 'Nama pelanggan (opsional, untuk poin loyalty)'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _completing ? null : _complete,
            icon: _completing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check_circle),
            label: Text('Selesaikan - ${rp(_grandTotal)}'),
          ),
        ],
      ),
    );
  }
}
