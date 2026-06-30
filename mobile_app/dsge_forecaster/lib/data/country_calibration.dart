/// Map fetched country macro data onto model parameters.
///
/// This is the "calibrate my model for my country" back-end block. It is pure
/// (no networking) so it can be unit-tested. Each override carries an
/// explanation string so the UI can show the user *why* a parameter changed and
/// from which observed series — calibration should never be a black box.
library;

import '../models/model_def.dart';
import 'worldbank.dart';

class ParamOverride {
  final String key;
  final double value;
  final String explanation;
  ParamOverride(this.key, this.value, this.explanation);
}

class CalibrationResult {
  final Map<String, double> params; // full param map (defaults + overrides)
  final List<ParamOverride> overrides;
  final List<String> notes; // indicators that were missing, etc.
  CalibrationResult(this.params, this.overrides, this.notes);
}

double _clamp(double v, double lo, double hi) =>
    v < lo ? lo : (v > hi ? hi : v);

/// Derive a quarterly discount factor β from the annual real interest rate.
double? _betaFromRealRate(CountryData data) {
  final r = data.value(WbIndicators.realInterestRate);
  if (r == null) return null;
  final quarterly = (r / 100.0) / 4.0;
  return 1.0 / (1.0 + quarterly);
}

CalibrationResult calibrateForCountry(ModelDef model, CountryData data) {
  final params = model.defaultParams();
  final overrides = <ParamOverride>[];
  final notes = <String>[];

  ParamDef? def(String k) {
    for (final p in model.parameters) {
      if (p.key == k) return p;
    }
    return null;
  }

  void apply(String key, double value, String why) {
    final d = def(key);
    if (d == null) return;
    final clamped = _clamp(value, d.min, d.max);
    params[key] = clamped;
    final note = clamped != value
        ? '$why (clamped to ${clamped.toStringAsFixed(3)})'
        : why;
    overrides.add(ParamOverride(key, clamped, note));
  }

  // β from the real interest rate (both models use β).
  final beta = _betaFromRealRate(data);
  if (beta != null) {
    apply('beta', beta,
        'β set from ${data.name} real interest rate '
        '(${data.value(WbIndicators.realInterestRate)!.toStringAsFixed(1)}% p.a.).');
  } else {
    notes.add('No real interest rate available — β left at the default.');
  }

  // Model-specific mappings.
  if (model.id == 'rbc') {
    final iyPct = data.value(WbIndicators.grossCapitalFormation);
    final alpha = params['alpha']!;
    final b = params['beta']!;
    if (iyPct != null) {
      final iy = iyPct / 100.0;
      // SS identity I/Y = δ·α / (1/β − 1 + δ). Solve for δ given target I/Y:
      //   δ = I/Y · (1/β − 1) / (α − I/Y)
      final num = iy * (1.0 / b - 1.0);
      final den = alpha - iy;
      if (den.abs() > 1e-6) {
        final delta = num / den;
        if (delta > 0) {
          apply('delta', delta,
              'δ implied by ${data.name} investment share I/Y = '
              '${iyPct.toStringAsFixed(1)}% of GDP and α=${alpha.toStringAsFixed(2)}.');
        } else {
          notes.add('Implied depreciation was non-positive — δ left at default.');
        }
      }
    } else {
      notes.add('No investment-share data — δ left at the default.');
    }
  }

  if (model.id == 'nk3') {
    // Persistence of the demand block proxied by the smoothness of GDP growth:
    // higher growth economies tend to show more persistent demand. We map the
    // (bounded) inflation level only as a transparency note, since the model is
    // in deviations and steady-state inflation does not enter its dynamics.
    final infl = data.value(WbIndicators.inflation);
    if (infl != null) {
      notes.add('${data.name} steady-state inflation ≈ '
          '${infl.toStringAsFixed(1)}% p.a. (informational; the deviation-form '
          'model dynamics do not depend on the inflation level).');
    }
  }

  return CalibrationResult(params, overrides, notes);
}
