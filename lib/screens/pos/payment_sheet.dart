import 'dart:async';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/services/payment_gateway_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/branch_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common_widgets.dart';

/// Payment flow: Tunai (quick cash buttons), Kasbon (wajib nama penghutang +
/// jatuh tempo), QRIS (Gapura Dana / Midtrans / Order Kuota dengan status
/// terverifikasi gateway; simulasi jelas ditandai), dan Split Payment.
class PaymentSheet extends StatefulWidget {
  const PaymentSheet({super.key});

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  String _method = AppConstants.payCash;
  final TextEditingController _cashCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _downCtrl = TextEditingController();
  final TextEditingController _splitCashCtrl = TextEditingController();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 14));
  Customer? _selectedCustomer;
  String _gatewayId = 'simulation';
  QrResult? _qr;
  Timer? _pollTimer;
  bool _processing = false;
  String? _error;
  double _adminFee = 0;

  @override
  void dispose() {
    _cashCtrl.dispose();
    _nameCtrl.dispose();
    _downCtrl.dispose();
    _splitCashCtrl.dispose();
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadGateways() async {
    final List<Map<String, dynamic>> gws =
        await PaymentGatewayService.enabledGateways();
    double fee = 0;
    if (gws.isNotEmpty) {
      _gatewayId = gws.first['id'] as String;
      fee = ((gws.first['adminFee'] ?? 0) as num).toDouble();
    }
    if (!mounted) return;
    setState(() => _adminFee = fee);
    final CartProvider cart = context.read<CartProvider>();
    cart.setAdminFee(_method.contains('QRIS') ? fee : 0);
  }

  Future<void> _createQr() async {
    setState(() {
      _processing = true;
      _error = null;
    });
    final SettingsProvider settings = context.read<SettingsProvider>();
    final CartProvider cart = context.read<CartProvider>();
    final double total = cart.total(settings);
    final QrResult r =
        await PaymentGatewayService.createQr(_gatewayId, 'QR-${DateTime.now().millisecondsSinceEpoch}', total);
    if (!mounted) return;
    setState(() {
      _qr = r;
      _processing = false;
      if (!r.ok) _error = r.error;
    });
    if (r.ok && !r.simulated) {
      _pollTimer = Timer.periodic(const Duration(seconds: 3), (Timer t) async {
        final bool paid = await PaymentGatewayService.verifyPayment(
            _gatewayId, r.invoiceNo);
        if (paid) {
          t.cancel();
          if (mounted) setState(() => _qr = null); // verified -> ready to finish
          if (mounted) {
            showSnack(context, 'Pembayaran QRIS TERVERIFIKASI gateway');
          }
        }
      });
    }
  }

  Future<void> _finish() async {
    final CartProvider cart = context.read<CartProvider>();
    final SettingsProvider settings = context.read<SettingsProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final BranchProvider branch = context.read<BranchProvider>();
    final ProductProvider products = context.read<ProductProvider>();
    final double total = cart.total(settings);

    double paid = 0;
    double? cashPart;
    double? qrisPart;
    if (_method == AppConstants.payCash) {
      paid = double.tryParse(_cashCtrl.text.replaceAll('.', '')) ?? 0;
      if (paid < total) {
        setState(() => _error = 'Uang tunai kurang dari total');
        return;
      }
    } else if (_method == AppConstants.payDebt) {
      if (_nameCtrl.text.trim().isEmpty) {
        setState(() => _error = 'Wajib isi / pilih nama penghutang');
        return;
      }
      paid = double.tryParse(_downCtrl.text.replaceAll('.', '')) ?? 0;
    } else if (_method == AppConstants.payQris) {
      if (_qr != null && _qr!.ok && !_qr!.simulated) {
        setState(() => _error = 'Menunggu verifikasi gateway...');
        return;
      }
      paid = total;
    } else if (_method == AppConstants.paySplit) {
      cashPart = double.tryParse(_splitCashCtrl.text.replaceAll('.', '')) ?? 0;
      qrisPart = (total - cashPart).clamp(0, total);
      if (cashPart < 0 || cashPart > total) {
        setState(() => _error = 'Porsi tunai tidak valid');
        return;
      }
      paid = total;
    }

    setState(() {
      _processing = true;
      _error = null;
    });
    final (Sale? sale, String result) = await cart.checkout(
      paymentMethod: _method,
      paidAmount: paid,
      auth: auth,
      settings: settings,
      branch: branch,
      products: products,
      customerName:
          _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim(),
      customerId: _selectedCustomer?.id,
      debtDueDate: _method == AppConstants.payDebt ? _dueDate.toIso8601String() : null,
      cashPortion: cashPart,
      qrisPortion: qrisPart,
      gatewayId: _gatewayId,
    );
    if (!mounted) return;
    setState(() => _processing = false);
    if (sale == null) {
      setState(() => _error = result);
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(sale);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadGateways();
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final CartProvider cart = context.watch<CartProvider>();
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final CustomerProvider customers = context.watch<CustomerProvider>();
    final double total = cart.total(settings);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.primaryDeep,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Tagihan',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.75),
                              fontSize: 12)),
                      Text(Fmt.rp(total),
                          style: const TextStyle(
                              color: Color(0xFFFBC02D),
                              fontSize: 26,
                              fontWeight: FontWeight.w900)),
                    ],
                  ),
                  const Spacer(),
                  Text('${cart.itemCount} item',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.7))),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment<String>(
                    value: AppConstants.payCash,
                    label: Text('Tunai'), icon: Icon(Icons.payments, size: 16)),
                ButtonSegment<String>(
                    value: AppConstants.payDebt,
                    label: Text('Kasbon'), icon: Icon(Icons.book_online, size: 16)),
                ButtonSegment<String>(
                    value: AppConstants.payQris,
                    label: Text('QRIS'), icon: Icon(Icons.qr_code, size: 16)),
                ButtonSegment<String>(
                    value: AppConstants.paySplit,
                    label: Text('Split'), icon: Icon(Icons.call_split, size: 16)),
              ],
              selected: <String>{_method},
              onSelectionChanged: (Set<String> s) {
                setState(() {
                  _method = s.first;
                  _qr = null;
                  _error = null;
                });
                cart.setAdminFee(_method.contains('QRIS') ? _adminFee : 0);
              },
            ),
            const SizedBox(height: 16),
            if (_method == AppConstants.payCash)
              _cashSection(c, total)
            else if (_method == AppConstants.payDebt)
              _debtSection(c, customers, total)
            else if (_method == AppConstants.payQris)
              _qrisSection(c, total)
            else
              _splitSection(c, total),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                    style: TextStyle(color: c.danger, fontSize: 12.5)),
              ),
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _processing ? null : _finish,
                icon: _processing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_circle),
                label: Text(_method == AppConstants.payDebt
                    ? 'Simpan Kasbon'
                    : 'Selesaikan Transaksi'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Tunai ----------
  Widget _cashSection(KP c, double total) {
    final double paid = double.tryParse(_cashCtrl.text.replaceAll('.', '')) ?? 0;
    final double change = paid - total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Uang diterima',
            style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
        const SizedBox(height: 8),
        TextField(
          controller: _cashCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
              prefixText: 'Rp ', suffixIcon: Icon(Icons.payments_outlined, color: c.subtext)),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            ActionChip(
                label: const Text('Uang Pas'),
                backgroundColor: c.accent,
                onPressed: () {
                  _cashCtrl.text = total.round().toString();
                  setState(() {});
                }),
            for (final int v in <int>[20000, 50000, 100000, 200000])
              ActionChip(
                label: Text(Fmt.rp(v)),
                onPressed: () {
                  _cashCtrl.text = v.toString();
                  setState(() {});
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          change >= 0
              ? 'Kembalian: ${Fmt.rp(change)}'
              : 'Kurang: ${Fmt.rp(-change)}',
          style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: change >= 0 ? c.success : c.danger),
        ),
      ],
    );
  }

  // ---------- Kasbon ----------
  Widget _debtSection(KP c, CustomerProvider customers, double total) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Nama Penghutang (wajib)',
            style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
        const SizedBox(height: 8),
        Autocomplete<Customer>(
          displayStringForOption: (Customer o) => o.name,
          optionsBuilder: (TextEditingValue v) {
            if (v.text.isEmpty) {
              return customers.customers.take(8);
            }
            return customers.customers.where((Customer cu) =>
                cu.name.toLowerCase().contains(v.text.toLowerCase()));
          },
          onSelected: (Customer cu) {
            _selectedCustomer = cu;
            _nameCtrl.text = cu.name;
          },
          fieldViewBuilder: (BuildContext ctx, TextEditingController ctrl,
              FocusNode focus, VoidCallback onSubmit) {
            ctrl.addListener(() {
              if (_nameCtrl.text != ctrl.text) {
                _nameCtrl.text = ctrl.text;
                _selectedCustomer = null;
              }
            });
            return TextField(
              controller: ctrl,
              focusNode: focus,
              decoration: const InputDecoration(
                  hintText: 'Ketik nama pelanggan (baru atau lama)'),
            );
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text('Jatuh tempo:', style: TextStyle(color: c.text, fontSize: 13)),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () async {
                final DateTime? d = await showDatePicker(
                  context: context,
                  initialDate: _dueDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (d != null) setState(() => _dueDate = d);
              },
              child: Text(Fmt.date(_dueDate)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('Cicilan awal (opsional, 0 = full kasbon)',
            style: TextStyle(color: c.text, fontSize: 13)),
        const SizedBox(height: 6),
        TextField(
          controller: _downCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(prefixText: 'Rp '),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: c.cardYellow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.border)),
          child: Text(
            'Kasbon tersimpan ke database dengan nama, total, tanggal & jam. Cicilan bisa dibayar bertahap, dan pengingat piutang otomatis muncul jika lewat jatuh tempo.',
            style: TextStyle(fontSize: 11, color: c.subtext, height: 1.4),
          ),
        ),
      ],
    );
  }

  // ---------- QRIS ----------
  Widget _qrisSection(KP c, double total) {
    final bool hasRealGateway = _gatewayId != 'simulation';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FutureBuilder<List<Map<String, dynamic>>>(
          future: PaymentGatewayService.enabledGateways(),
          builder: (BuildContext ctx,
              AsyncSnapshot<List<Map<String, dynamic>>> snap) {
            final List<Map<String, dynamic>> gws =
                snap.data ?? const <Map<String, dynamic>>[];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Gateway QRIS',
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: <ButtonSegment<String>>[
                    const ButtonSegment<String>(
                        value: 'simulation', label: Text('Simulasi')),
                    ...gws.map((Map<String, dynamic> g) => ButtonSegment<String>(
                        value: g['id'] as String,
                        label: Text(AppConstants.gatewayNames[g['id']] ?? '-'))),
                  ],
                  selected: <String>{_gatewayId},
                  onSelectionChanged: (Set<String> s) =>
                      setState(() => _gatewayId = s.first),
                ),
                const SizedBox(height: 6),
                Text(
                  hasRealGateway
                      ? 'Status pembayaran diverifikasi lewat status API gateway.'
                      : 'Mode Simulasi: untuk integrasi nyata aktifkan gateway di Integrasi API (Gapura Dana / Midtrans / Order Kuota).',
                  style: TextStyle(fontSize: 10.5, color: c.subtext),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        if (_qr == null)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _processing ? null : _createQr,
              icon: const Icon(Icons.qr_code_2),
              label: const Text('Buat QRIS Dinamis'),
            ),
          )
        else if (_qr!.ok)
          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.border)),
                child: BarcodeWidget(
                  barcode: Barcode.qrCode(),
                  data: _qr!.qrData,
                  width: 210,
                  height: 210,
                ),
              ),
              const SizedBox(height: 8),
              Text(_qr!.simulated
                  ? 'MODE SIMULASI - scan dengan aplikasi e-wallet akan gagal. Gunakan tombol konfirmasi simulasi di bawah.'
                  : 'Menunggu verifikasi gateway (polling otomatis tiap 3 detik)...',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: c.subtext)),
              if (_qr!.simulated)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton(
                    onPressed: () => setState(() => _qr = null),
                    child: const Text('Konfirmasi Pembayaran (Simulasi Terverifikasi)'),
                  ),
                ),
            ],
          )
        else
          Text(_qr!.error ?? '',
              style: TextStyle(color: c.danger, fontSize: 12)),
      ],
    );
  }

  // ---------- Split ----------
  Widget _splitSection(KP c, double total) {
    final double cash = double.tryParse(_splitCashCtrl.text.replaceAll('.', '')) ?? 0;
    final double qris = (total - cash).clamp(0, total);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Porsi Tunai',
            style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
        const SizedBox(height: 8),
        TextField(
          controller: _splitCashCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(prefixText: 'Rp '),
          onChanged: (_) => setState(() {}),
        ),
        Wrap(
          spacing: 8,
          children: <Widget>[
            ActionChip(
                label: const Text('Uang Pas Tunai'),
                onPressed: () {
                  _splitCashCtrl.text = total.round().toString();
                  setState(() {});
                }),
            for (final int v in <int>[10000, 20000, 50000, 100000])
              ActionChip(
                label: Text(Fmt.rp(v)),
                onPressed: () {
                  final int cur =
                      int.tryParse(_splitCashCtrl.text) ?? 0;
                  _splitCashCtrl.text = (cur + v).toString();
                  setState(() {});
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Porsi QRIS: ${Fmt.rp(qris)}',
            style: TextStyle(
                fontWeight: FontWeight.w800, color: c.accentDeep, fontSize: 15)),
        const SizedBox(height: 8),
        Text(
          'Satu transaksi dibayar kombinasi Tunai + QRIS. Porsi QRIS diverifikasi gateway; pastikan sudah dibayar sebelum menyelesaikan.',
          style: TextStyle(fontSize: 11, color: c.subtext, height: 1.4),
        ),
      ],
    );
  }
}
