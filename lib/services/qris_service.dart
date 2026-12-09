import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../data/repo.dart';

/// QRIS payment integration (Gapura Dana / Midtrans / Order Kuota).
///
/// Real payments ALWAYS follow the gateway status (webhook callback or
/// status polling) — never a manual confirmation tap.
/// Without gateway credentials configured, the module runs in clearly
/// labelled DEMO mode so the app is still usable offline.
class QrisService {
  static const providers = ['gapura', 'midtrans', 'orderkuota'];

  static Future<Map<String, String>> config() async {
    return {
      'provider': await R.i.getSetting(SK.qrisProvider) ?? 'gapura',
      'api_url': (await R.i.getSetting(SK.qrisApiUrl)) ?? '',
      'api_key': (await R.i.getSetting(SK.qrisApiKey)) ?? '',
      'merchant_id': (await R.i.getSetting(SK.qrisMerchantId)) ?? '',
      'admin_fee': (await R.i.getSetting(SK.qrisAdminFee)) ?? '0',
    };
  }

  static bool isLive(Map<String, String> cfg) =>
      cfg['api_url']!.startsWith('http') && cfg['api_key']!.isNotEmpty;

  /// Creates a payment intent. Returns a status object:
  /// {ok, mode: live|demo, ref, qr_string, message}
  static Future<Map<String, dynamic>> createIntent({
    required String invoiceNo,
    required double amount,
  }) async {
    final cfg = await config();
    if (!isLive(cfg)) {
      return {
        'ok': true,
        'mode': 'demo',
        'ref': 'DEMO-$invoiceNo',
        'qr_string': 'KASIRIN-DEMO|INVOICE=$invoiceNo|AMOUNT=${amount.toStringAsFixed(0)}',
        'message': 'Mode Demo: gateway QRIS belum dikonfigurasi. Status menunggu; '
            'pembayaran nyata akan otomatis terverifikasi lewat webhook/polling gateway.',
      };
    }
    try {
      final res = await http.post(
        Uri.parse('${cfg['api_url']}/qris/create'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${cfg['api_key']}',
        },
        body: jsonEncode({
          'merchant_id': cfg['merchant_id'],
          'invoice_no': invoiceNo,
          'amount': amount,
          'provider': cfg['provider'],
        }),
      ).timeout(const Duration(seconds: 15));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return {
        'ok': res.statusCode == 200,
        'mode': 'live',
        'ref': data['ref'] ?? invoiceNo,
        'qr_string': data['qr_string'] ?? data['qr'] ?? '',
        'message': res.statusCode == 200 ? 'QRIS dibuat' : 'Gateway error: ${res.body}',
      };
    } catch (e) {
      return {'ok': false, 'mode': 'live', 'ref': '', 'qr_string': '', 'message': 'Gagal: $e'};
    }
  }

  /// Polls gateway transaction status. LIVE mode only trusts the gateway
  /// response (same source as the webhook callback).
  static Future<bool> checkPaid(String invoiceNo) async {
    final cfg = await config();
    if (!isLive(cfg)) return false;
    try {
      final res = await http.get(
        Uri.parse('${cfg['api_url']}/qris/status?invoice_no=$invoiceNo'),
        headers: {'Authorization': 'Bearer ${cfg['api_key']}'},
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final status = (data['status'] ?? data['transaction_status'] ?? '').toString().toLowerCase();
      return status == 'paid' || status == 'settlement' || status == 'success';
    } catch (_) {
      return false;
    }
  }

  /// Webhook verification (when the gateway pushes to the app's configured
  /// relay). Verifies a shared secret before accepting the state.
  static Future<bool> verifyWebhook(Map<String, dynamic> payload, String signature) async {
    final cfg = await config();
    final key = cfg['api_key'] ?? '';
    final expected = base64Encode(utf8.encode('${cfg['merchant_id']}:${payload['invoice_no']}:$key'));
    return signature == expected;
  }

  static Future<double> adminFee() async {
    final cfg = await config();
    return double.tryParse(cfg['admin_fee'] ?? '0') ?? 0;
  }
}
