import 'package:flutter_test/flutter_test.dart';

import 'package:dsge_forecaster/models/model_library.dart';
import 'package:dsge_forecaster/models/forecast.dart';
import 'package:dsge_forecaster/data/country_calibration.dart';
import 'package:dsge_forecaster/data/worldbank.dart';

void main() {
  group('New Keynesian 3-equation model', () {
    test('solves to a stable solution at default calibration', () {
      final eng = ForecastEngine(newKeynesian3, newKeynesian3.defaultParams());
      expect(eng.stable, isTrue);
      expect(eng.spectralRadius, lessThan(1.0));
    });

    test('contractionary monetary shock: i up, output gap down, inflation down',
        () {
      final eng = ForecastEngine(newKeynesian3, newKeynesian3.defaultParams());
      final r = eng.impulseResponse('ev', horizon: 8);
      double impact(String key) =>
          r.series.firstWhere((s) => s.varKey == key).values[0];
      expect(impact('i'), greaterThan(0));
      expect(impact('ygap'), lessThan(0));
      expect(impact('pi'), lessThan(0));
    });

    test('cost-push shock is stagflationary: inflation up, output gap down', () {
      final eng = ForecastEngine(newKeynesian3, newKeynesian3.defaultParams());
      final r = eng.impulseResponse('eu', horizon: 8);
      double impact(String key) =>
          r.series.firstWhere((s) => s.varKey == key).values[0];
      expect(impact('pi'), greaterThan(0));
      expect(impact('ygap'), lessThan(0));
    });

    test('high shock persistence stays stable (spectral radius = max rho)', () {
      final p = newKeynesian3.defaultParams()..['rho_g'] = 0.95;
      final eng = ForecastEngine(newKeynesian3, p);
      expect(eng.stable, isTrue);
      expect(eng.spectralRadius, closeTo(0.95, 1e-3));
    });

    // Documents a known limitation: this solver returns the minimum-state-
    // variable solution and does NOT certify determinacy, so a Taylor-principle
    // violation still yields a (non-unique) stable response rather than an
    // instability flag. Determinacy is the user's responsibility.
    test('phi_pi < 1 still solves (determinacy is not certified)', () {
      final p = newKeynesian3.defaultParams()..['phi_pi'] = 0.5;
      final eng = ForecastEngine(newKeynesian3, p);
      expect(eng.stable, isTrue); // intentional: see comment above
    });
  });

  group('Real Business Cycle model', () {
    test('TFP shock: textbook signs and relative volatilities', () {
      final eng = ForecastEngine(rbc, rbc.defaultParams());
      expect(eng.stable, isTrue);
      final r = eng.impulseResponse('e_z', horizon: 10);
      double impact(String key) =>
          r.series.firstWhere((s) => s.varKey == key).values[0];
      // all rise on impact
      expect(impact('y'), greaterThan(0));
      expect(impact('c'), greaterThan(0));
      expect(impact('i'), greaterThan(0));
      expect(impact('l'), greaterThan(0));
      // investment is the most volatile, consumption the smoothest
      expect(impact('i'), greaterThan(impact('y')));
      expect(impact('y'), greaterThan(impact('c')));
      // end-of-period capital rises on impact (k_t = δ·i_t) and keeps building
      // as investment stays high — production uses the predetermined k_{t-1}.
      final k = r.series.firstWhere((s) => s.varKey == 'k').values;
      expect(k[0], greaterThan(0));
      expect(k[1], greaterThan(k[0]));
    });
  });

  group('country calibration (pure, offline)', () {
    test('beta derived from a real interest rate, delta from investment share',
        () {
      final data = CountryData('XX', 'Testland', {
        WbIndicators.realInterestRate: Observation(
            WbIndicators.realInterestRate, 4.0, 2022), // 4% p.a.
        WbIndicators.grossCapitalFormation: Observation(
            WbIndicators.grossCapitalFormation, 22.0, 2022), // 22% of GDP
      });
      final calib = calibrateForCountry(rbc, data);
      // 4% annual -> 1% quarterly -> beta ~ 1/1.01 ~ 0.990
      expect(calib.params['beta']!, closeTo(0.990, 0.002));
      // a positive depreciation should be implied and within slider bounds
      expect(calib.params['delta']!, greaterThan(0.0));
      expect(calib.params['delta']!, lessThanOrEqualTo(0.10));
      // and the model still solves with the country calibration
      final eng = ForecastEngine(rbc, calib.params);
      expect(eng.stable, isTrue);
    });

    test('missing data leaves parameters at defaults and records a note', () {
      final data = CountryData('XX', 'Emptyland', {});
      final calib = calibrateForCountry(rbc, data);
      expect(calib.params['beta'], rbc.defaultParams()['beta']);
      expect(calib.notes, isNotEmpty);
    });
  });
}
