/// Declarative description of a solvable linear DSGE model.
///
/// A [ModelDef] knows its variables, shocks and tunable parameters, and how to
/// assemble the canonical-form matrices (A, B, C, D) from a parameter map. The
/// UI drives everything off this: it renders one slider per [ParamDef] and one
/// chart series per variable.
library;

import 'linalg.dart';

class ParamDef {
  final String key;
  final String label;
  final double min;
  final double max;
  final double defaultValue;
  final String description;

  const ParamDef({
    required this.key,
    required this.label,
    required this.min,
    required this.max,
    required this.defaultValue,
    this.description = '',
  });
}

class VarDef {
  final String key;
  final String label;
  final String sector; // policy | firm | household | exogenous
  const VarDef(this.key, this.label, this.sector);
}

class ShockDef {
  final String key;
  final String label;
  const ShockDef(this.key, this.label);
}

/// Returned by a model's matrix builder.
class ModelMatrices {
  final Mat a, b, c, d;
  ModelMatrices(this.a, this.b, this.c, this.d);
}

typedef MatrixBuilder = ModelMatrices Function(Map<String, double> params);

class ModelDef {
  final String id;
  final String name;
  final String reference; // the paper / chapter it mirrors in DSGE_mod
  final String summary;
  final List<VarDef> variables;
  final List<ShockDef> shocks;
  final List<ParamDef> parameters;
  final MatrixBuilder builder;

  const ModelDef({
    required this.id,
    required this.name,
    required this.reference,
    required this.summary,
    required this.variables,
    required this.shocks,
    required this.parameters,
    required this.builder,
  });

  Map<String, double> defaultParams() =>
      {for (final p in parameters) p.key: p.defaultValue};

  int indexOfVar(String key) => variables.indexWhere((v) => v.key == key);
}
