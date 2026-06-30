import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import 'country_screen.dart';
import 'forecast_screen.dart';

class CalibrationScreen extends StatelessWidget {
  const CalibrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final model = app.model;

    return Scaffold(
      appBar: AppBar(title: Text('Calibrate · ${model.name}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.public),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        app.country == null
                            ? 'Calibrate for a country'
                            : 'Calibrated for ${app.countryData?.name ?? app.country!.name}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  const Text(
                    'Pull live macro data from the World Bank and map it onto '
                    'this model’s parameters.',
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.travel_explore),
                      label: Text(app.country == null
                          ? 'Choose country'
                          : 'Change country'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const CountryScreen()),
                      ),
                    ),
                  ),
                  if (app.calibration != null &&
                      app.calibration!.overrides.isNotEmpty) ...[
                    const Divider(),
                    Text('Data-driven parameters',
                        style: Theme.of(context).textTheme.labelLarge),
                    for (final o in app.calibration!.overrides)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• ${o.explanation}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                    for (final note in app.calibration!.notes)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('· $note',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontStyle: FontStyle.italic)),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Parameters',
                  style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(Icons.restart_alt),
                label: const Text('Reset'),
                onPressed: app.resetParams,
              ),
            ],
          ),
          for (final p in model.parameters)
            _ParamSlider(
              label: p.label,
              description: p.description,
              min: p.min,
              max: p.max,
              value: app.params[p.key] ?? p.defaultValue,
              onChanged: (v) => app.setParam(p.key, v),
            ),
          const SizedBox(height: 80),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.show_chart),
        label: const Text('Forecast'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ForecastScreen()),
        ),
      ),
    );
  }
}

class _ParamSlider extends StatelessWidget {
  final String label;
  final String description;
  final double min, max, value;
  final ValueChanged<double> onChanged;

  const _ParamSlider({
    required this.label,
    required this.description,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(label)),
            Text(value.toStringAsFixed(3),
                style: const TextStyle(fontFeatures: [])),
          ]),
          Slider(
            min: min,
            max: max,
            value: value.clamp(min, max).toDouble(),
            onChanged: onChanged,
          ),
          if (description.isNotEmpty)
            Text(description,
                style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
