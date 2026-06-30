import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../purchase/iap.dart';

/// Shown in place of the chart until the one-time unlock is purchased.
class Paywall extends StatelessWidget {
  const Paywall({super.key});

  @override
  Widget build(BuildContext context) {
    final iap = context.watch<PurchaseManager>();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 48),
            const SizedBox(height: 16),
            Text('Unlock forecasting',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text(
              'Browsing and calibrating models is free. A single one-time '
              'purchase unlocks unlimited on-device forecasts and impulse '
              'responses — no subscription, no server.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (!iap.available)
              const Text('Store is unavailable on this device right now.')
            else if (iap.pending)
              const CircularProgressIndicator()
            else
              FilledButton.icon(
                icon: const Icon(Icons.lock_open),
                label: Text(iap.product == null
                    ? 'Unlock'
                    : 'Unlock — ${iap.priceLabel}'),
                onPressed: iap.buy,
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: iap.restore,
              child: const Text('Restore purchase'),
            ),
            if (iap.lastError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(iap.lastError!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
    );
  }
}
