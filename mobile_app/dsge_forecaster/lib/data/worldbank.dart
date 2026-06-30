/// World Bank Open Data client.
///
/// The World Bank API is free and needs no key:
///   https://api.worldbank.org/v2/country/{ISO}/indicator/{IND}?format=json
///
/// We fetch a small set of macro indicators and return the most recent
/// non-null observation for each, which the calibration layer maps onto model
/// parameters.
library;

import 'dart:convert';
import 'package:http/http.dart' as http;

/// Indicators we pull and what they mean for calibration.
class WbIndicators {
  static const realInterestRate = 'FR.INR.RINR'; // % annual
  static const inflation = 'FP.CPI.TOTL.ZG'; // % annual
  static const grossCapitalFormation = 'NE.GDI.TOTL.ZS'; // % of GDP -> I/Y
  static const householdConsumption = 'NE.CON.PRVT.ZS'; // % of GDP -> C/Y
  static const govConsumption = 'NE.CON.GOVT.ZS'; // % of GDP
  static const gdpGrowth = 'NY.GDP.MKTP.KD.ZG'; // % annual

  static const all = [
    realInterestRate,
    inflation,
    grossCapitalFormation,
    householdConsumption,
    govConsumption,
    gdpGrowth,
  ];

  static const labels = {
    realInterestRate: 'Real interest rate (% p.a.)',
    inflation: 'Inflation, CPI (% p.a.)',
    grossCapitalFormation: 'Investment share I/Y (% GDP)',
    householdConsumption: 'Consumption share C/Y (% GDP)',
    govConsumption: 'Government share G/Y (% GDP)',
    gdpGrowth: 'Real GDP growth (% p.a.)',
  };
}

class Observation {
  final String indicator;
  final double value;
  final int year;
  Observation(this.indicator, this.value, this.year);
}

class CountryData {
  final String iso;
  final String name;
  final Map<String, Observation> observations;
  CountryData(this.iso, this.name, this.observations);

  double? value(String indicator) => observations[indicator]?.value;
}

class Country {
  final String iso2;
  final String name;
  const Country(this.iso2, this.name);
}

/// A compact built-in country list (extend freely). ISO-2 codes are accepted
/// by the World Bank API.
const List<Country> kCountries = [
  Country('US', 'United States'),
  Country('GB', 'United Kingdom'),
  Country('DE', 'Germany'),
  Country('FR', 'France'),
  Country('IT', 'Italy'),
  Country('ES', 'Spain'),
  Country('JP', 'Japan'),
  Country('CN', 'China'),
  Country('IN', 'India'),
  Country('BR', 'Brazil'),
  Country('CA', 'Canada'),
  Country('AU', 'Australia'),
  Country('AM', 'Armenia'),
  Country('TR', 'Turkey'),
  Country('ZA', 'South Africa'),
  Country('MX', 'Mexico'),
  Country('KR', 'Korea, Rep.'),
  Country('RU', 'Russian Federation'),
  Country('NG', 'Nigeria'),
  Country('ID', 'Indonesia'),
];

class WorldBankClient {
  final http.Client _client;
  WorldBankClient([http.Client? client]) : _client = client ?? http.Client();

  Future<CountryData> fetch(Country country,
      {List<String> indicators = WbIndicators.all}) async {
    final obs = <String, Observation>{};
    String resolvedName = country.name;
    // World Bank lets us request several indicators in one call using the
    // "source" syntax, but per-indicator calls are simpler and robust.
    for (final ind in indicators) {
      final uri = Uri.parse(
          'https://api.worldbank.org/v2/country/${country.iso2}/indicator/$ind'
          '?format=json&per_page=60&mrnev=1'); // most recent non-empty value
      try {
        final resp = await _client.get(uri).timeout(const Duration(seconds: 15));
        if (resp.statusCode != 200) continue;
        final decoded = json.decode(resp.body);
        if (decoded is! List || decoded.length < 2 || decoded[1] is! List) {
          continue;
        }
        final rows = decoded[1] as List;
        for (final row in rows) {
          final v = row['value'];
          if (v == null) continue;
          final year = int.tryParse('${row['date']}') ?? 0;
          final country0 = row['country'];
          if (country0 is Map && country0['value'] is String) {
            resolvedName = country0['value'] as String;
          }
          obs[ind] = Observation(ind, (v as num).toDouble(), year);
          break; // mrnev=1 already gives the latest, but be defensive
        }
      } catch (_) {
        // Skip an indicator that fails; the calibration layer falls back to
        // the model default for anything missing.
        continue;
      }
    }
    return CountryData(country.iso2, resolvedName, obs);
  }

  void close() => _client.close();
}
