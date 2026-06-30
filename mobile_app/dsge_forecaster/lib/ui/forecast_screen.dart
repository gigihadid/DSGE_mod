import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../purchase/iap.dart';
import '../widgets/forecast_chart.dart';
import 'paywall.dart';

class ForecastScreen extends StatefulWidget {
  const ForecastScreen({super.key});

  @override
  State<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends State<ForecastScreen> {
  late Set<String> _visible;
  bool _initialised = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final iap = context.watch<PurchaseManager>();
    final model = app.model;

    if (!_initialised) {
      // Default to the non-exogenous (observable) variables.
      _visible = {
        for (final v in model.variables)
          if (v.sector != 'exogenous') v.key
      };
      _initialised = true;
    }

    return Scaffold(
      appBar: AppBar(title: Text('Forecast · ${model.name}')),
      body: !iap.unlocked
          ? const Paywall()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // shock selector
                Text('Impulse response to a shock',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final s in model.shocks)
                      ChoiceChip(
                        label: Text(s.label),
                        selected: app.selectedShock == s.key,
                        onSelected: (_) => app.setShock(s.key),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(children: [
                  const Text('Horizon'),
                  Expanded(
                    child: Slider(
                      min: 4,
                      max: 40,
                      divisions: 9,
                      label: '${app.horizon}',
                      value: app.horizon.toDouble(),
                      onChanged: (v) => app.setHorizon(v.round()),
                    ),
                  ),
                  Text('${app.horizon}q'),
                ]),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Run forecast'),
                  onPressed: () => app.run(impulse: true),
                ),
                const SizedBox(height: 16),
                if (app.result != null) ...[
                  if (app.result!.warning != null)
                    Card(
                      color: Theme.of(context).colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(app.result!.warning!),
                      ),
                    ),
                  if (app.result!.stable) ...[
                    Text(
                      'Stable solution (spectral radius '
                      '${app.result!.spectralRadius.toStringAsFixed(3)}).',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    ForecastChart(result: app.result!, visibleKeys: _visible),
                    const SizedBox(height: 16),
                    Text('Variables',
                        style: Theme.of(context).textTheme.titleSmall),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final v in model.variables)
                          FilterChip(
                            label: Text(v.label),
                            selected: _visible.contains(v.key),
                            onSelected: (sel) => setState(() {
                              if (sel) {
                                _visible.add(v.key);
                              } else {
                                _visible.remove(v.key);
                              }
                            }),
                          ),
                      ],
                    ),
                  ],
                ] else
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                        child: Text('Pick a shock and tap “Run forecast”.')),
                  ),
              ],
            ),
    );
  }
}
