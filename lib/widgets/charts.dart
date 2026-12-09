import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// Renders any of the 10 chart types produced by Gemini function calling.
/// Types: bar, line, pie, donut, area, stacked_bar, horizontal_bar,
/// scatter, radar, combo.
class ChartRenderer extends StatelessWidget {
  final ChartSpec spec;
  final double height;
  const ChartRenderer({super.key, required this.spec, this.height = 260});

  static const List<Color> palette = [
    Color(0xFFF9A825), Color(0xFF5D4037), Color(0xFF2E7D32),
    Color(0xFF1565C0), Color(0xFFC62828), Color(0xFF00838F),
    Color(0xFF6D4C41), Color(0xFFEF6C00), Color(0xFF7B1FA2), Color(0xFF455A64),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final axisColor = dark ? const Color(0xFFB9A79E) : const Color(0xFF757575);
    Widget body;
    switch (spec.type) {
      case 'line':
        body = _line(dark, axisColor, area: false);
        break;
      case 'area':
        body = _line(dark, axisColor, area: true);
        break;
      case 'pie':
        body = _pie(donut: false);
        break;
      case 'donut':
        body = _pie(donut: true);
        break;
      case 'stacked_bar':
        body = _bar(dark, axisColor, stacked: true);
        break;
      case 'horizontal_bar':
        body = _horizontalBar(context);
        break;
      case 'scatter':
        body = _scatter(dark, axisColor);
        break;
      case 'radar':
        body = _radar(dark, axisColor);
        break;
      case 'combo':
        body = _combo(dark, axisColor);
        break;
      case 'bar':
      default:
        body = _bar(dark, axisColor, stacked: false);
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF332622) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: dark ? const Color(0xFF4A3830) : const Color(0xFFEAE0D3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(spec.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        SizedBox(height: height, width: double.infinity, child: body),
        if (spec.type == 'combo' && spec.values2.isNotEmpty) const SizedBox(height: 6),
        if (spec.type == 'combo' && spec.values2.isNotEmpty)
          Row(children: [
            _legend(const Color(0xFFF9A825), spec.series1),
            const SizedBox(width: 14),
            _legend(const Color(0xFF1565C0), spec.series2 ?? 'Seri 2'),
          ]),
      ]),
    );
  }

  Widget _legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ]);

  double get _maxVal {
    double m = 0;
    for (final v in spec.values) {
      if (v > m) m = v;
    }
    for (final v in spec.values2) {
      if (v > m) m = v;
    }
    return m <= 0 ? 1 : m * 1.15;
  }

  // ---- BAR ----
  Widget _bar(bool dark, Color axis, {bool stacked = false}) {
    return BarChart(BarChartData(
      maxY: stacked ? _maxVal : _maxVal,
      gridData: FlGridData(show: true, drawVerticalLine: false, getDrawingHorizontalLine: (v) => FlLine(color: axis.withValues(alpha: .15), strokeWidth: 1)),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 42,
            getTitlesWidget: (v, meta) => _axisLabel(spec.labels, v, axis),
          ),
        ),
      ),
      barTouchData: BarTouchData(enabled: false),
      barGroups: List.generate(spec.values.length, (i) {
        final v = spec.values[i];
        final v2 = i < spec.values2.length ? spec.values2[i] : 0.0;
        return BarChartGroupData(x: i, barRods: [
          BarChartRodData(
            toY: stacked ? (v + v2) : v,
            width: stacked ? 26 : 18,
            borderRadius: BorderRadius.circular(4),
            color: stacked ? const Color(0xFF1565C0) : palette[i % palette.length],
            rodStackItems: stacked
                ? [BarChartRodStackItem(0, v, const Color(0xFFF9A825)), BarChartRodStackItem(v, v + v2, const Color(0xFF1565C0))]
                : null,
          ),
        ]);
      }),
    ));
  }

  // ---- LINE / AREA ----
  Widget _line(bool dark, Color axis, {required bool area}) {
    return LineChart(LineChartData(
      minY: 0,
      maxY: _maxVal,
      gridData: FlGridData(show: true, getDrawingHorizontalLine: (v) => FlLine(color: axis.withValues(alpha: .15), strokeWidth: 1)),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 44, getTitlesWidget: (v, m) => Text(_compactNum(v), style: TextStyle(fontSize: 9, color: axis)))),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(showTitles: true, reservedSize: 30, interval: (spec.labels.length / 8).clamp(1, 12).toDouble(),
              getTitlesWidget: (v, meta) => _axisLabel(spec.labels, v, axis)),
        ),
      ),
      lineTouchData: const LineTouchData(enabled: false),
      lineBarsData: [
        LineChartBarData(
          spots: List.generate(spec.values.length, (i) => FlSpot(i.toDouble(), spec.values[i])),
          isCurved: true,
          color: const Color(0xFFF9A825),
          barWidth: 3,
          dotData: const FlDotData(show: true, getDotPainter: _dotPainter),
          belowBarData: BarAreaData(
            show: area,
            color: const Color(0xFFF9A825).withValues(alpha: .25),
          ),
        ),
        if (spec.values2.isNotEmpty)
          LineChartBarData(
            spots: List.generate(spec.values2.length, (i) => FlSpot(i.toDouble(), spec.values2[i])),
            isCurved: true,
            color: const Color(0xFF1565C0),
            barWidth: 3,
            dotData: const FlDotData(show: true, getDotPainter: _dotPainter),
          ),
      ],
    ));
  }

  static FlDotPainter _dotPainter(FlSpot spot, double xPercentage, LineChartBarData bar, int index) =>
      FlDotCirclePainter(radius: 3, color: bar.color ?? const Color(0xFFF9A825));

  static String _compactNum(num v) {
    if (v >= 1000000000) return '${(v / 1000000000).toStringAsFixed(1)}M';
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}jt';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(0)}rb';
    return v.toStringAsFixed(0);
  }

  // ---- PIE / DONUT ----
  Widget _pie({required bool donut}) {
    final total = spec.values.fold<double>(0, (s, v) => s + v);
    return Row(children: [
      Expanded(
        child: PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: donut ? 48 : 0,
          sections: List.generate(spec.values.length, (i) {
            final v = spec.values[i];
            final pct = total > 0 ? v / total * 100 : 0;
            return PieChartSectionData(
              value: v,
              color: palette[i % palette.length],
              radius: donut ? 34 : 56,
              title: pct >= 8 ? '${pct.toStringAsFixed(0)}%' : '',
              titleStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white),
            );
          }),
        )),
      ),
      SizedBox(
        width: 130,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(spec.labels.length, (i) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Container(width: 10, height: 10, color: palette[i % palette.length]),
                const SizedBox(width: 6),
                Expanded(child: Text(spec.labels[i], style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
              ]),
            );
          }),
        ),
      ),
    ]);
  }

  // ---- HORIZONTAL BAR (custom, always readable) ----
  Widget _horizontalBar(BuildContext context) {
    final maxV = _maxVal;
    return ListView.builder(
      itemCount: spec.labels.length,
      itemBuilder: (ctx, i) {
        final v = spec.values[i];
        final c = palette[i % palette.length];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(child: Text(spec.labels[i], style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
              Text(_compactNum(v), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 3),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (v / maxV).clamp(0, 1).toDouble()),
              duration: const Duration(milliseconds: 600),
              builder: (ctx, t, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: t,
                child: Container(height: 12, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6))),
              ),
            ),
          ]),
        );
      },
    );
  }

  // ---- SCATTER ----
  Widget _scatter(bool dark, Color axis) {
    final n = spec.values.length;
    return ScatterChart(ScatterChartData(
      minY: 0,
      maxY: _maxVal,
      gridData: FlGridData(show: true, getDrawingHorizontalLine: (v) => FlLine(color: axis.withValues(alpha: .15), strokeWidth: 1)),
      borderData: FlBorderData(show: true, border: Border.all(color: axis.withValues(alpha: .3))),
      titlesData: FlTitlesData(
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 44, getTitlesWidget: (v, m) => Text(_compactNum(v), style: TextStyle(fontSize: 9, color: axis)))),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 26, getTitlesWidget: (v, m) => _axisLabel(spec.labels, v, axis))),
      ),
      scatterTouchData: ScatterTouchData(enabled: false),
      scatterSpots: List.generate(n, (i) {
        final x = n > 1 ? i * 10 / (n - 1) : 5.0;
        return ScatterSpot(x, spec.values[i],
            dotPainter: FlDotCirclePainter(radius: 7, color: palette[i % palette.length]));
      }),
    ));
  }

  // ---- RADAR ----
  Widget _radar(bool dark, Color axis) {
    return RadarChart(RadarChartData(
      dataSets: [
        RadarDataSet(
          dataEntries: List.generate(spec.values.length, (i) => RadarEntry(value: spec.values[i])),
          borderColor: const Color(0xFFF9A825),
          fillColor: const Color(0xFFF9A825).withValues(alpha: .28),
          borderWidth: 2,
        ),
        if (spec.values2.isNotEmpty)
          RadarDataSet(
            dataEntries: List.generate(spec.values2.length, (i) => RadarEntry(value: spec.values2[i])),
            borderColor: const Color(0xFF1565C0),
            fillColor: const Color(0xFF1565C0).withValues(alpha: .20),
            borderWidth: 2,
          ),
      ],
      radarBorderData: BorderSide(color: axis.withValues(alpha: .4)),
      gridBorderData: BorderSide(color: axis.withValues(alpha: .2)),
      tickCount: 4,
      titleTextStyle: TextStyle(fontSize: 10, color: dark ? const Color(0xFFF5EFE6) : const Color(0xFF4E342E)),
      getTitle: (index, angle) => RadarChartTitle(text: spec.labels[index]),
    ));
  }

  // ---- COMBO (bar + line overlay) ----
  Widget _combo(bool dark, Color axis) {
    return Stack(children: [
      BarChart(BarChartData(
        maxY: _maxVal,
        gridData: FlGridData(show: true, getDrawingHorizontalLine: (v) => FlLine(color: axis.withValues(alpha: .15), strokeWidth: 1)),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 30, getTitlesWidget: (v, m) => _axisLabel(spec.labels, v, axis))),
        ),
        barTouchData: BarTouchData(enabled: false),
        barGroups: List.generate(spec.values.length, (i) {
          return BarChartGroupData(x: i, barRods: [
            BarChartRodData(toY: spec.values[i], width: 20, color: const Color(0xFFF9A825).withValues(alpha: .85), borderRadius: BorderRadius.circular(4)),
          ]);
        }),
      )),
      IgnorePointer(
        child: LineChart(LineChartData(
          minY: 0,
          maxY: _maxVal,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: const FlTitlesData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: List.generate(spec.values2.length, (i) => FlSpot(i.toDouble(), spec.values2[i])),
              isCurved: true,
              color: const Color(0xFF1565C0),
              barWidth: 3,
              dotData: const FlDotData(show: true, getDotPainter: _dotPainter),
            ),
          ],
        )),
      ),
    ]);
  }

  Widget _axisLabel(List<String> labels, double v, Color color) {
    final i = v.toInt();
    if (i < 0 || i >= labels.length) return const SizedBox.shrink();
    final text = labels[i].length > 7 ? '${labels[i].substring(0, 7)}…' : labels[i];
    return Text(text, style: TextStyle(fontSize: 9, color: color));
  }
}
