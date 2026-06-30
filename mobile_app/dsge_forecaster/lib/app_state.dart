/// Central app state: the chosen model, its current calibration, any country
/// overlay, and the most recent forecast result.
library;

import 'package:flutter/foundation.dart';

import 'models/model_def.dart';
import 'models/model_library.dart';
import 'models/forecast.dart';
import 'data/worldbank.dart';
import 'data/country_calibration.dart';

class AppState extends ChangeNotifier {
  ModelDef _model = modelLibrary.first;
  late Map<String, double> _params = _model.defaultParams();

  Country? _country;
  CountryData? _countryData;
  CalibrationResult? _calibration;
  bool _loadingCountry = false;
  String? _countryError;

  String? _selectedShock;
  int _horizon = 16;
  ForecastResult? _result;

  // -- getters ---------------------------------------------------------------
  ModelDef get model => _model;
  Map<String, double> get params => _params;
  Country? get country => _country;
  CountryData? get countryData => _countryData;
  CalibrationResult? get calibration => _calibration;
  bool get loadingCountry => _loadingCountry;
  String? get countryError => _countryError;
  String get selectedShock =>
      _selectedShock ?? (_model.shocks.isNotEmpty ? _model.shocks.first.key : '');
  int get horizon => _horizon;
  ForecastResult? get result => _result;

  // -- model selection -------------------------------------------------------
  void selectModel(ModelDef m) {
    _model = m;
    _params = m.defaultParams();
    _selectedShock = m.shocks.isNotEmpty ? m.shocks.first.key : null;
    _country = null;
    _countryData = null;
    _calibration = null;
    _result = null;
    notifyListeners();
  }

  // -- calibration -----------------------------------------------------------
  void setParam(String key, double value) {
    _params = Map<String, double>.from(_params)..[key] = value;
    notifyListeners();
  }

  void resetParams() {
    _params = _model.defaultParams();
    _calibration = null;
    notifyListeners();
  }

  void setShock(String shockKey) {
    _selectedShock = shockKey;
    notifyListeners();
  }

  void setHorizon(int h) {
    _horizon = h;
    notifyListeners();
  }

  // -- country calibration ---------------------------------------------------
  Future<void> applyCountry(Country country,
      {WorldBankClient? client}) async {
    _country = country;
    _loadingCountry = true;
    _countryError = null;
    notifyListeners();

    final wb = client ?? WorldBankClient();
    try {
      final data = await wb.fetch(country);
      _countryData = data;
      final calib = calibrateForCountry(_model, data);
      _calibration = calib;
      _params = Map<String, double>.from(calib.params);
      if (data.observations.isEmpty) {
        _countryError =
            'No data returned for ${country.name}. Parameters left at defaults.';
      }
    } catch (e) {
      _countryError = 'Could not load country data: $e';
    } finally {
      _loadingCountry = false;
      if (client == null) wb.close();
      notifyListeners();
    }
  }

  // -- run -------------------------------------------------------------------
  ForecastResult run({bool impulse = true, Map<String, double>? initialState}) {
    final engine = ForecastEngine(_model, _params);
    _result = impulse
        ? engine.impulseResponse(selectedShock, horizon: _horizon)
        : engine.forecast(initialState ?? const {}, horizon: _horizon);
    notifyListeners();
    return _result!;
  }
}
