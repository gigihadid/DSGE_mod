import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../widgets/forecast_chart.dart' show kSectorColors;

/// Browse the full DSGE_mod corpus (read-only reference data bundled from the
/// economic_monitor tool).
class ReferenceScreen extends StatelessWidget {
  const ReferenceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Model library (reference)')),
      body: FutureBuilder<Catalog>(
        future: Catalog.load(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final cat = snap.data!;
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  '${cat.modelCount} models from the open-source DSGE_mod '
                  'collection. The on-device solver covers the linear families; '
                  'the rest are shown here for reference with their most '
                  'systemic variables.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              for (final m in cat.models)
                ExpansionTile(
                  title: Text(m.name),
                  subtitle: Text(
                      '${m.variables} vars · ${m.equations} eqs · ${m.connections} connections'),
                  children: [
                    for (final v in m.top)
                      ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 6,
                          backgroundColor:
                              kSectorColors[v.sector] ?? Colors.blueGrey,
                        ),
                        title: Text(v.label),
                        trailing: Text(v.sector,
                            style: Theme.of(context).textTheme.labelSmall),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
