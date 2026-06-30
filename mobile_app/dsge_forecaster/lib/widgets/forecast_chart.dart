import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/forecast.dart';

/// Colour per economic sector so a glance at the chart legend tells the user
/// which agent each line belongs to.
const Map<String, Color> kSectorColors = {
  'policy': Color(0xFFD62728),
  'firm': Color(0xFF1F77B4),
  'household': Color(0xFF2CA02C),
  'exogenous': Color(0xFF7F7F7F),
  'market': Color(0xFF9467BD),
};

class ForecastChart extends StatelessWidget {
  final ForecastResult result;
  final Set<String> visibleKeys;
  const ForecastChart({super.key, required this.result, required this.visibleKeys});

  @override
  Widget build(BuildContext context) {
    final shown =
        result.series.where((s) => visibleKeys.contains(s.varKey)).toList();
    if (shown.isEmpty) {
      return const Center(child: Text('Select at least one variable to plot.'));
    }

    double minY = 0, maxY = 0;
    for (final s in shown) {
      for (final v in s.values) {
        if (v < minY) minY = v;
        if (v > maxY) maxY = v;
      }
    }
    if (minY == maxY) {
      minY -= 1;
      maxY += 1;
    }
    final pad = (maxY - minY) * 0.1;

    final bars = <LineChartBarData>[
      for (final s in shown)
        LineChartBarData(
          spots: [
            for (var t = 0; t < s.values.length; t++)
              FlSpot(t.toDouble(), s.values[t]),
          ],
          isCurved: true,
          barWidth: 2.5,
          color: kSectorColors[s.sector] ?? Colors.blueGrey,
          dotData: const FlDotData(show: false),
        ),
    ];

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1.4,
          child: LineChart(
            LineChartData(
              minY: minY - pad,
              maxY: maxY + pad,
              lineBarsData: bars,
              extraLinesData: ExtraLinesData(horizontalLines: [
                HorizontalLine(y: 0, color: Colors.grey.withOpacity(0.5), strokeWidth: 1),
              ]),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
                bottomTitles: AxisTitles(
                  axisNameWidget: const Text('Periods (quarters)'),
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: (result.horizon / 4).ceilToDouble(),
                    getTitlesWidget: (v, _) => Text(v.toInt().toString(),
                        style: const TextStyle(fontSize: 10)),
                  ),
                ),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              gridData: const FlGridData(show: true),
              borderData: FlBorderData(show: true),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final s in shown)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                    width: 14,
                    height: 3,
                    color: kSectorColors[s.sector] ?? Colors.blueGrey),
                const SizedBox(width: 4),
                Text(s.label, style: const TextStyle(fontSize: 12)),
              ]),
          ],
        ),
      ],
    );
  }
}
