import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../data/models.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';

/// Gallery proving all 10 AI chart types render correctly.
/// The same renderer is used by Gemini function calling output.
class AiChartsScreen extends StatelessWidget {
  const AiChartsScreen({super.key});

  static const List<Map<String, String>> _catalog = [
    {'type': 'bar', 'label': 'Bar - penjualan per hari'},
    {'type': 'line', 'label': 'Line - tren omzet'},
    {'type': 'pie', 'label': 'Pie - komposisi kategori'},
    {'type': 'donut', 'label': 'Donut - metode pembayaran'},
    {'type': 'area', 'label': 'Area - omzet kumulatif'},
    {'type': 'stacked_bar', 'label': 'Stacked Bar - tunai vs QRIS'},
    {'type': 'horizontal_bar', 'label': 'Horizontal Bar - top produk'},
    {'type': 'scatter', 'label': 'Scatter - transaksi vs omzet'},
    {'type': 'radar', 'label': 'Radar - kesehatan bisnis'},
    {'type': 'combo', 'label': 'Combo - omzet (bar) vs laba (line)'},
  ];

  ChartSpec _spec(String type) {
    const labels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    switch (type) {
      case 'pie':
        return ChartSpec(type: type, title: 'Contoh', labels: ['Makanan', 'Minuman', 'Snack', 'Sembako'], values: [45, 30, 15, 10]);
      case 'stacked_bar':
        return ChartSpec(
          type: type, title: 'Contoh', labels: labels,
          values: [400, 520, 380, 610, 700, 850, 760],
          values2: [150, 220, 190, 280, 310, 400, 350],
          series1: 'Tunai', series2: 'QRIS',
        );
      case 'scatter':
        return ChartSpec(type: type, title: 'Contoh', labels: ['T1', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'T8'], values: [10, 25, 40, 55, 70, 85, 95, 120]);
      case 'radar':
        return ChartSpec(
          type: type, title: 'Contoh',
          labels: ['Omzet', 'Laba', 'Pelanggan', 'Stok', 'Kasbon', 'Retur'],
          values: [75, 60, 85, 70, 40, 90],
          series1: 'Bulan ini',
        );
      case 'combo':
        return ChartSpec(
          type: type, title: 'Contoh', labels: labels,
          values: [400, 520, 380, 610, 700, 850, 760],
          values2: [120, 160, 110, 190, 230, 290, 250],
          series1: 'Omzet', series2: 'Laba',
        );
      case 'horizontal_bar':
        return ChartSpec(type: type, title: 'Contoh', labels: ['Indomie', 'Aqua', 'Teh Pucuk', 'Gula', 'Beras'], values: [120, 98, 76, 54, 33]);
      case 'donut':
        return ChartSpec(type: type, title: 'Contoh', labels: ['Tunai', 'QRIS', 'Kasbon'], values: [55, 35, 10]);
      default:
        return ChartSpec(type: type, title: 'Contoh', labels: labels, values: [400, 520, 380, 610, 700, 850, 760], series1: 'Omzet');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('10 Jenis Grafik AI')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (final c in _catalog) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Text('${App.chartTypes.indexOf(c['type']!) + 1}. ${c['label']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
            ChartRenderer(spec: _spec(c['type']!), height: 230),
          ],
          const SponsorFooter(),
        ],
      ),
    );
  }
}
