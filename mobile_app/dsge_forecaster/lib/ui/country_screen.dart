import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/worldbank.dart';

class CountryScreen extends StatelessWidget {
  const CountryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Calibrate for a country')),
      body: Column(
        children: [
          if (app.loadingCountry) const LinearProgressIndicator(),
          if (app.countryError != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(app.countryError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (app.countryData != null) _DataSummary(app: app),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: kCountries.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final c = kCountries[i];
                final selected = app.country?.iso2 == c.iso2;
                return ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(c.name),
                  trailing: selected ? const Icon(Icons.check) : null,
                  onTap: app.loadingCountry
                      ? null
                      : () => app.applyCountry(c),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DataSummary extends StatelessWidget {
  final AppState app;
  const _DataSummary({required this.app});

  @override
  Widget build(BuildContext context) {
    final data = app.countryData!;
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${data.name} — latest World Bank data',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final ind in WbIndicators.all)
            if (data.observations.containsKey(ind))
              Text(
                '${WbIndicators.labels[ind]}: '
                '${data.observations[ind]!.value.toStringAsFixed(2)} '
                '(${data.observations[ind]!.year})',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              icon: const Icon(Icons.check),
              label: const Text('Use this calibration'),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}
