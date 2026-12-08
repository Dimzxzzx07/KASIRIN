import 'dart:convert';

/// Chart specification produced by the AI via function calling.
/// Supports 10 chart types rendered with fl_chart / custom widgets.
class ChartSpec {
  final String type; // bar|line|pie|donut|area|stackedBar|horizontalBar|scatter|radar|comboBarLine
  final String title;
  final List<String> labels;
  final List<ChartSeries> series;
  final List<List<double>> points; // for scatter
  final String summary;
  final bool stacked;

  const ChartSpec({
    required this.type,
    required this.title,
    required this.labels,
    required this.series,
    this.points = const [],
    this.summary = '',
    this.stacked = false,
  });

  bool get isPieFamily => type == 'pie' || type == 'donut';
  bool get isScatter => type == 'scatter';
  bool get isRadar => type == 'radar';

  Map<String, dynamic> toJson() => {
        'type': type,
        'title': title,
        'labels': labels,
        'series': series.map((ChartSeries s) => s.toJson()).toList(),
        'points': points,
        'summary': summary,
        'stacked': stacked,
      };

  static ChartSpec fromJson(Map<String, dynamic> j) {
    final List<dynamic> labels = (j['labels'] ?? []) as List<dynamic>;
    final List<dynamic> series = (j['series'] ?? []) as List<dynamic>;
    final List<dynamic> points = (j['points'] ?? []) as List<dynamic>;
    return ChartSpec(
      type: ((j['type'] ?? 'bar') as String).trim(),
      title: (j['title'] ?? 'Grafik') as String,
      labels: labels.map((dynamic e) => e.toString()).toList(),
      series: series.map((dynamic s) => ChartSeries.fromJson(s as Map<String, dynamic>)).toList(),
      points: points.map((dynamic p) {
        if (p is List) {
          return p
              .map((dynamic v) => double.tryParse(v.toString()) ?? 0.0)
              .toList();
        }
        return <double>[];
      }).toList(),
      summary: (j['summary'] ?? '') as String,
      stacked: (j['stacked'] ?? false) as bool,
    );
  }

  static ChartSpec? tryDecode(String raw) {
    try {
      return ChartSpec.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  String encode() => jsonEncode(toJson());
}

class ChartSeries {
  final String name;
  final List<double> data;
  const ChartSeries({required this.name, required this.data});

  Map<String, dynamic> toJson() => {'name': name, 'data': data};

  static ChartSeries fromJson(Map<String, dynamic> j) => ChartSeries(
        name: (j['name'] ?? 'Seri') as String,
        data: ((j['data'] ?? []) as List<dynamic>)
            .map((dynamic v) => double.tryParse(v.toString()) ?? 0.0)
            .toList(),
      );
}

/// The render_chart function declaration sent to Gemini (tool calling).
const Map<String, dynamic> kRenderChartTool = {
  'function_declarations': [
    {
      'name': 'render_chart',
      'description':
          'Render an interactive chart from store data. ALWAYS use this tool when the user asks for a graph, chart, or visualization. Available types: bar, line, pie, donut, area, stackedBar, horizontalBar, scatter, radar, comboBarLine.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'type': {
            'type': 'STRING',
            'enum': [
              'bar', 'line', 'pie', 'donut', 'area', 'stackedBar',
              'horizontalBar', 'scatter', 'radar', 'comboBarLine'
            ],
            'description': 'Chart type the user asked for (or the most suitable one).'
          },
          'title': {'type': 'STRING', 'description': 'Chart title in Indonesian.'},
          'labels': {
            'type': 'ARRAY',
            'items': {'type': 'STRING'},
            'description': 'X axis labels / category names.'
          },
          'series': {
            'type': 'ARRAY',
            'items': {
              'type': 'OBJECT',
              'properties': {
                'name': {'type': 'STRING'},
                'data': {
                  'type': 'ARRAY',
                  'items': {'type': 'NUMBER'}
                }
              },
              'required': ['name', 'data']
            },
            'description': 'One or more data series (same length as labels).'
          },
          'points': {
            'type': 'ARRAY',
            'items': {
              'type': 'ARRAY',
              'items': {'type': 'NUMBER'}
            },
            'description': 'Scatter only: list of [x, y] pairs.'
          },
          'summary': {
            'type': 'STRING',
            'description': 'One-sentence insight caption in Indonesian.'
          }
        },
        'required': ['type', 'title', 'labels', 'series', 'summary']
      }
    }
  ]
};
