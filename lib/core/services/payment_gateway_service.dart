import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../constants/app_constants.dart';
import '../database/database_helper.dart';

/// QRIS payment gateway adapters: Gapura Dana, Midtrans, Order Kuota.
/// Payment status is VERIFIED from the gateway (polling status endpoint /
/// webhook companion backend), not by a manual confirm button.
/// Without gateway credentials the module falls back to a clearly labelled
/// SIMULATION mode so cashiers can still practice and record QRIS flows.
class PaymentGatewayService {
  static Future<Map<String, dynamic>> config(String gwId) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .raw('SELECT value FROM settings WHERE key = ?', ['gw_$gwId']);
    if (rows.isEmpty) {
      return {'enabled': false, 'merchantId': '', 'apiKey': '',
          'baseUrl': '', 'adminFee': 0.0};
    }
    try {
      final Map<String, dynamic> c =
          jsonDecode((rows.first['value'] ?? '{}') as String) as Map<String, dynamic>;
      return {
        'enabled': c['enabled'] == true,
        'merchantId': (c['merchantId'] ?? '') as String,
        'apiKey': (c['apiKey'] ?? '') as String,
        'baseUrl': (c['baseUrl'] ?? '') as String,
        'adminFee': ((c['adminFee'] ?? 0) as num).toDouble(),
      };
    } catch (_) {
      return {'enabled': false, 'merchantId': '', 'apiKey': '',
          'baseUrl': '', 'adminFee': 0.0};
    }
  }

  static Future<void> saveConfig(String gwId, Map<String, dynamic> c) async {
    await DatabaseHelper.instance.rawUpdate(
      'INSERT OR REPLACE INTO settings(key, value) VALUES(?, ?)',
      ['gw_$gwId', jsonEncode(c)]);
  }

  static Future<List<Map<String, dynamic>>> enabledGateways() async {
    final List<Map<String, dynamic>> out = [];
    for (final String id in AppConstants.gatewayNames.keys) {
      final Map<String, dynamic> c = await config(id);
      if (c['enabled'] == true) out.add({'id': id, ...c});
    }
    return out;
  }

  /// Creates a QRIS charge. Returns a QrResult with qr payload/data.
  static Future<QrResult> createQr(
      String gwId, String invoiceNo, double amount) async {
    final Map<String, dynamic> c = await config(gwId);
    if (c['enabled'] != true || (c['baseUrl'] as String).isEmpty) {
      return QrResult.simulated(invoiceNo, amount);
    }
    try {
      if (gwId == AppConstants.gwMidtrans) {
        // Midtrans Snap QRIS via direct API (server key Basic auth).
        final String serverKey = (c['apiKey'] as String);
        final String basic =
            base64Encode(utf8.encode('$serverKey:'));
        final http.Response resp = await http.post(
          Uri.parse('${c['baseUrl']}/v2/charge'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Basic $basic',
          },
          body: jsonEncode({
            'payment_type': 'qris',
            'transaction_details': {
              'order_id': invoiceNo,
              'gross_amount': amount.round(),
            },
            'qris': {'acquirer': 'gopay'},
          }),
        ).timeout(const Duration(seconds: 30));
        final Map<String, dynamic> data = jsonDecode(resp.body) as Map<String, dynamic>;
        final List<dynamic> actions =
            (data['actions'] ?? []) as List<dynamic>;
        String qr = '';
        for (final dynamic a in actions) {
          if ((a as Map<String, dynamic>)['name'] == 'generate-qr-code') {
            qr = (a['url'] ?? '') as String;
          }
        }
        qr = (data['qr_string'] as String?) ?? qr;
        if (qr.isEmpty) {
          return QrResult.failed('Midtrans: ${(data['status_message'] ?? resp.body)}');
        }
        return QrResult(gwId, invoiceNo, amount, qr, simulated: false);
      }
      // Generic adapter for Gapura Dana / Order Kuota style APIs.
      final http.Response resp = await http.post(
        Uri.parse('${c['baseUrl']}/qris/create'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'merchant_id': c['merchantId'],
          'api_key': c['apiKey'],
          'invoice': invoiceNo,
          'amount': amount,
        }),
      ).timeout(const Duration(seconds: 30));
      final Map<String, dynamic> data = jsonDecode(resp.body) as Map<String, dynamic>;
      final String qr = ((data['qr_string'] ?? data['qr'] ?? data['qris'] ?? '') as String);
      if (qr.isEmpty) {
        return QrResult.failed('Gateway tidak mengembalikan QR: ${resp.body.length > 200 ? resp.body.substring(0, 200) : resp.body}');
      }
      return QrResult(gwId, invoiceNo, amount, qr, simulated: false);
    } catch (e) {
      return QrResult.failed('Gagal membuat QRIS: $e');
    }
  }

  /// Polls the gateway for a VERIFIED payment status.
  static Future<bool> verifyPayment(String gwId, String invoiceNo) async {
    final Map<String, dynamic> c = await config(gwId);
    if (c['enabled'] != true || (c['baseUrl'] as String).isEmpty) {
      // Simulation: treated as verified through the in-app confirm flow.
      return true;
    }
    try {
      if (gwId == AppConstants.gwMidtrans) {
        final String basic = base64Encode(utf8.encode('${c['apiKey']}:'));
        final http.Response resp = await http.get(
          Uri.parse('${c['baseUrl']}/v2/$invoiceNo/status'),
          headers: {'Accept': 'application/json', 'Authorization': 'Basic $basic'},
        ).timeout(const Duration(seconds: 20));
        final Map<String, dynamic> data = jsonDecode(resp.body) as Map<String, dynamic>;
        final String st = (data['transaction_status'] ?? '') as String;
        return st == 'settlement' || st == 'capture';
      }
      final http.Response resp = await http.get(
        Uri.parse('${c['baseUrl']}/qris/status?invoice=$invoiceNo&api_key=${c['apiKey']}'),
      ).timeout(const Duration(seconds: 20));
      final Map<String, dynamic> data = jsonDecode(resp.body) as Map<String, dynamic>;
      final String st = ((data['status'] ?? data['payment_status'] ?? '') as String).toLowerCase();
      return st == 'paid' || st == 'settlement' || st == 'success' || st == 'settled';
    } catch (_) {
      return false;
    }
  }

  static Future<double> adminFee(String gwId) async {
    final Map<String, dynamic> c = await config(gwId);
    return ((c['adminFee'] ?? 0) as num).toDouble();
  }
}

class QrResult {
  final String gatewayId;
  final String invoiceNo;
  final double amount;
  final String qrData;
  final bool simulated;
  final String? error;
  final String id;

  const QrResult._(this.gatewayId, this.invoiceNo, this.amount, this.qrData,
      this.simulated, this.error, this.id);

  factory QrResult(String gwId, String invoiceNo, double amount, String qr,
      {bool simulated = false}) =>
      QrResult._(gwId, invoiceNo, amount, qr, simulated, null,
          DateTime.now().microsecondsSinceEpoch.toString());

  factory QrResult.simulated(String invoiceNo, double amount) {
    final Random r = Random();
    final String crc =
        List.generate(4, (int i) => r.nextInt(16).toRadixString(16).toUpperCase()).join();
    final String payload =
        '00020101021126610014ID.KASIRIN.QRIS0118${invoiceNo}5204581453033605802ID5910WarungDemo6007JAKARTA54${amount.toStringAsFixed(2).length}${amount.toStringAsFixed(2)}6304$crc';
    return QrResult._('simulation', invoiceNo, amount, payload, true, null,
        DateTime.now().microsecondsSinceEpoch.toString());
  }

  factory QrResult.failed(String message) => QrResult._(
      'error', '', 0, '', false, message,
      DateTime.now().microsecondsSinceEpoch.toString());

  bool get ok => error == null;
}
