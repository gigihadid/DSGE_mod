import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models/model_library.dart';
import 'calibration_screen.dart';
import 'reference_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('DSGE Forecaster'),
        actions: [
          IconButton(
            icon: const Icon(Icons.library_books_outlined),
            tooltip: 'Reference library',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ReferenceScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => _about(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Choose a model',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Each model solves on your device — pick one, calibrate it (optionally '
            'for your country), then forecast its variables.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          for (final m in modelLibrary)
            Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  app.selectModel(m);
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const CalibrationScreen(),
                  ));
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(m.name,
                                style: Theme.of(context).textTheme.titleMedium),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(m.reference,
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(fontStyle: FontStyle.italic)),
                      const SizedBox(height: 8),
                      Text(m.summary,
                          style: Theme.of(context).textTheme.bodyMedium),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, children: [
                        Chip(
                          label: Text('${m.variables.length} variables'),
                          visualDensity: VisualDensity.compact,
                        ),
                        Chip(
                          label: Text('${m.shocks.length} shocks'),
                          visualDensity: VisualDensity.compact,
                        ),
                        Chip(
                          label: Text('${m.parameters.length} parameters'),
                          visualDensity: VisualDensity.compact,
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _about(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('About'),
        content: const SingleChildScrollView(
          child: Text(
            'DSGE Forecaster solves compact log-linear DSGE models entirely on '
            'your device using a rational-expectations solver, so there is no '
            'server and no subscription.\n\n'
            'Models mirror families from the open-source DSGE_mod collection. '
            'Country calibration uses free World Bank Open Data.\n\n'
            'For research and education. Forecasts are model-implied responses, '
            'not investment advice.',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close')),
        ],
      ),
    );
  }
}
