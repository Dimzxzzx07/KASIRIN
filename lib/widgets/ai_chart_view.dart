import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/services/chart_spec.dart';
import '../core/theme/app_theme.dart';

/// Renders any of the 10 chart types the AI can produce through the
/// render_chart function call (Gemini tool calling).
class AiChartView extends StatelessWidget {
  final ChartSpec spec;
  const AiChartView({super.key, required this.spec});

  static const List<Color> _colors = <Color>[
    Color(0xFF5D4037), Color(0xFFFBC02D), Color(0xFFF9A825),
    Color(0xFF2E7D32), Color(0xFF0277BD), Color(0xFFC62828),
    Color(0xFF7B1FA2), Color(0xFF00838F), Color(0xFF8D6E63),
    Color(0xFFEF6C00),
  ];

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.cardYellow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(spec.title,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: c.text)),
          const SizedBox(height: 10),
          SizedBox(
            height: _height,
            child: _build(context, c),
          ),
          if (spec.summary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(spec.summary,
                style: TextStyle(fontSize: 11.5, color: c.subtext, height: 1.35)),
          ],
        ],
      ),
    );
  }

  double get _height {
    switch (spec.type) {
      case 'pie':
      case 'donut':
        return 220;
      case 'radar':
        return 260;
      case 'horizontalBar':
        return (spec.labels.length * 40 + 24).clamp(160, 420).toDouble();
      default:
        return 230;
    }
  }

  Widget _build(BuildContext context, KP c) {
    switch (spec.type) {
      case 'bar':
        return _bar(context, c, stacked: false);
      case 'stackedBar':
        return _bar(context, c, stacked: true);
      case 'line':
        return _line(context, c, area: false);
      case 'area':
        return _line(context, c, area: true);
      case 'pie':
        return _pie(context, c, donut: false);
      case 'donut':
        return _pie(context, c, donut: true);
      case 'horizontalBar':
        return _horizontalBars(context, c);
      case 'scatter':
        return _scatter(context, c);
      case 'radar':
        return _radar(context, c);
      case 'comboBarLine':
        return _combo(context, c);
      default:
        return _bar(context, c, stacked: false);
    }
  }

  List<Color> seriesColors(int n) => List<Color>.generate(
      n, (int i) => _colors[i % _colors.length]);

  FlTitlesData _titles(KP c, {bool left = true, bool bottom = true}) {
    return FlTitlesData(
      show: true,
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: left,
          reservedSize: 46,
          interval: null,
          getTitlesWidget: (double v, TitleMeta meta) => Text(
            _compactNum(v),
            style: TextStyle(fontSize: 9, color: c.subtext),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: bottom,
          reservedSize: 30,
          getTitlesWidget: (double v, TitleMeta meta) {
            final int i = v.toInt();
            if (i < 0 || i >= spec.labels.length) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _shorten(spec.labels[i]),
                style: TextStyle(fontSize: 8.5, color: c.subtext),
              ),
            );
          },
        ),
      ),
    );
  }

  static String _compactNum(double v) {
    if (v.abs() >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}jt';
    if (v.abs() >= 1000) return '${(v / 1000).toStringAsFixed(0)}rb';
    return v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
  }

  static String _shorten(String s) =>
      s.length > 8 ? '${s.substring(0, 7)}…' : s;

  Widget _bar(BuildContext context, KP c, {required bool stacked}) {
    final int n = spec.series.length;
    final List<Color> colors = seriesColors(n);
    return BarChart(
      BarChartData(
        maxY: _maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (double v) => FlLine(
              color: c.border, strokeWidth: 0.6),
        ),
        borderData: FlBorderData(show: false),
        titlesData: _titles(c),
        barGroups: List<BarChartGroupData>.generate(spec.labels.length,
            (int i) {
          final List<double> vals =
              spec.series.map((ChartSeries s) => _at(s.data, i)).toList();
          return BarChartGroupData(
            x: i,
            barsSpace: 4,
            barRods: [
              if (stacked)
                BarChartRodData(
                  toY: vals.fold<double>(0, (double a, double b) => a + b),
                  width: 16,
                  borderRadius: BorderRadius.circular(4),
                  rodStackItems: _stackItems(vals, colors),
                )
              else
                ...List<BarChartRodData>.generate(n, (int si) => BarChartRodData(
                      toY: vals[si],
                      color: colors[si],
                      width: spec.series.length > 1 ? 8 : 16,
                      borderRadius: BorderRadius.circular(4),
                    )),
            ],
          );
        }),
      ),
    );
  }

  List<BarChartRodStackItem> _stackItems(List<double> vals, List<Color> colors) {
    final List<BarChartRodStackItem> items = <BarChartRodStackItem>[];
    double acc = 0;
    for (int i = 0; i < vals.length; i++) {
      items.add(BarChartRodStackItem(acc, acc + vals[i], colors[i]));
      acc += vals[i];
    }
    return items;
  }

  double get _maxY {
    double m = 0;
    if (spec.isScatter) {
      for (final List<double> p in spec.points) {
        if (p.length >= 2) m = m > p[1] ? m : p[1];
      }
    } else if (spec.stacked) {
      for (int i = 0; i < spec.labels.length; i++) {
        double sum = 0;
        for (final ChartSeries s in spec.series) {
          sum += _at(s.data, i);
        }
        m = m > sum ? m : sum;
      }
    } else {
      for (final ChartSeries s in spec.series) {
        for (final double v in s.data) {
          m = m > v ? m : v;
        }
      }
    }
    return m <= 0 ? 10 : m * 1.2;
  }

  Widget _line(BuildContext context, KP c, {required bool area}) {
    final int n = spec.series.length;
    final List<Color> colors = seriesColors(n);
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: _maxY,
        gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (double v) =>
                FlLine(color: c.border, strokeWidth: 0.6)),
        borderData: FlBorderData(show: false),
        titlesData: _titles(c),
        lineBarsData: List<LineChartBarData>.generate(n, (int si) {
          final List<double> data = spec.series[si].data;
          return LineChartBarData(
            spots: List<FlSpot>.generate(
                data.length, (int i) => FlSpot(i.toDouble(), data[i])),
            isCurved: true,
            color: colors[si],
            barWidth: 2.6,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
                show: area && n == 1,
                color: colors[si].withOpacity(0.18)),
          );
        }),
      ),
    );
  }

  Widget _pie(BuildContext context, KP c, {required bool donut}) {
    final List<double> data =
        spec.series.isEmpty ? <double>[] : spec.series.first.data;
    final List<Color> colors = seriesColors(data.length);
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: donut ? 44 : 0,
              sections: List<PieChartSectionData>.generate(data.length, (int i) {
                final double v = data[i];
                final double total =
                    data.fold<double>(0, (double a, double b) => a + b);
                final String pct = total > 0
                    ? '${(v / total * 100).toStringAsFixed(0)}%'
                    : '';
                return PieChartSectionData(
                  value: v,
                  color: colors[i],
                  radius: 52,
                  title: pct,
                  titleStyle: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
                );
              }),
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List<Widget>.generate(data.length, (int i) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                          color: colors[i],
                          borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_shorten(spec.labels[i])}  ${_compactNum(data[i])}',
                      style: TextStyle(fontSize: 9.5, color: c.text),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ]),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _horizontalBars(BuildContext context, KP c) {
    final List<double> data =
        spec.series.isEmpty ? <double>[] : spec.series.first.data;
    final double max =
        data.fold<double>(0.000001, (double a, double b) => a > b ? a : b);
    final List<Color> colors = seriesColors(data.length);
    return ListView.builder(
      itemCount: data.length,
      padding: EdgeInsets.zero,
      itemBuilder: (BuildContext ctx, int i) {
        final double frac = (data[i] / max).clamp(0, 1);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                child: Text(_shorten(spec.labels[i]),
                    style: TextStyle(fontSize: 10.5, color: c.text),
                    overflow: TextOverflow.ellipsis),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: frac,
                    minHeight: 16,
                    backgroundColor: c.border,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(colors[i]),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: Text(_compactNum(data[i]),
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 10.5, color: c.subtext,
                        fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _scatter(BuildContext context, KP c) {
    return ScatterChart(
      ScatterChartData(
        minY: 0,
        maxY: _maxY,
        gridData: FlGridData(
            show: true,
            getDrawingHorizontalLine: (double v) =>
                FlLine(color: c.border, strokeWidth: 0.5),
            getDrawingVerticalLine: (double v) =>
                FlLine(color: c.border, strokeWidth: 0.5)),
        borderData: FlBorderData(show: false),
        titlesData: _titles(c),
        scatterSpots: spec.points
            .where((List<double> p) => p.length >= 2)
            .map((List<double> p) =>
                ScatterSpot(p[0], p[1], dotPainter: FlDotCirclePainter(
                  radius: 6,
                  color: _colors.first,
                )))
            .toList(),
      ),
    );
  }

  Widget _radar(BuildContext context, KP c) {
    final List<double> data =
        spec.series.isEmpty ? <double>[] : spec.series.first.data;
    return RadarChart(
      RadarChartData(
        dataSets: [
          RadarDataSet(
            dataEntries:
                data.map((double v) => RadarEntry(value: v)).toList(),
            fillColor: _colors.first.withOpacity(0.25),
            borderColor: _colors.first,
            borderWidth: 2,
          ),
          if (spec.series.length > 1)
            RadarDataSet(
              dataEntries: spec.series[1]
                  .data
                  .map((double v) => RadarEntry(value: v))
                  .toList(),
              fillColor: _colors[1].withOpacity(0.25),
              borderColor: _colors[1],
              borderWidth: 2,
            ),
        ],
        getTitle: (int index, double angle) => RadarChartTitle(text: _shorten(spec.labels[index])),
        titleTextStyle: TextStyle(fontSize: 9, color: c.subtext),
        tickCount: 4,
        radarBorderData: BorderSide(color: c.border),
        gridBorderData: BorderSide(color: c.border),
      ),
    );
  }

  Widget _combo(BuildContext context, KP c) {
    final int n = spec.series.length;
    final List<Color> colors = seriesColors(n);
    final ChartSeries bars = spec.series.first;
    final ChartSeries lines =
        n > 1 ? spec.series[1] : ChartSeries(name: '', data: <double>[]);
    return Stack(children: [
      BarChart(
        BarChartData(
          maxY: _maxY,
          gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (double v) =>
                  FlLine(color: c.border, strokeWidth: 0.6)),
          borderData: FlBorderData(show: false),
          titlesData: _titles(c),
          barGroups: List<BarChartGroupData>.generate(spec.labels.length,
              (int i) => BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                      toY: _at(bars.data, i),
                      color: colors[0].withOpacity(0.55),
                      width: 18,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ])),
        ),
      ),
      IgnorePointer(
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: _maxY,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: const FlTitlesData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: List<FlSpot>.generate(spec.labels.length,
                    (int i) => FlSpot(i.toDouble(), _at(lines.data, i))),
                isCurved: true,
                color: colors[1],
                barWidth: 3,
                dotData: const FlDotData(show: true),
              ),
            ],
          ),
        ),
      ),
    ]);
  }

  static double _at(List<double> data, int i) =>
      i < data.length ? data[i] : 0;
}
