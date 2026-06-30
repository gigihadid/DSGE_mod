/// The bundled, on-device-solvable model library.
///
/// These are compact log-linear models whose canonical-form matrices were
/// derived and numerically validated (IRF signs + stability) before being
/// ported here, so the app never ships unproven dynamics. Each mirrors a model
/// family from the parent DSGE_mod repository.
///
/// Adding a model is purely declarative: provide its [VarDef]s, [ShockDef]s,
/// [ParamDef]s and a builder that assembles A, B, C, D from the parameters.
library;

import 'linalg.dart';
import 'model_def.dart';

// --------------------------------------------------------------------------
// 3-equation New Keynesian model (mirrors Gali_2015 / Gali_2008 chapter 3).
// x = [ygap, pi, i, g(demand), u(cost-push), v(MP)] ; eps = [eg, eu, ev]
// Validated: contractionary MP shock -> i↑, ygap↓, pi↓ (decay at rho_v).
// --------------------------------------------------------------------------
final ModelDef newKeynesian3 = ModelDef(
  id: 'nk3',
  name: 'New Keynesian (3-equation)',
  reference: 'Galí (2015), Monetary Policy, Inflation, and the Business Cycle, ch. 3',
  summary:
      'Dynamic IS curve, New Keynesian Phillips curve and a Taylor rule, driven '
      'by demand, cost-push and monetary policy shocks. The workhorse model for '
      'monetary policy analysis.',
  variables: const [
    VarDef('ygap', 'Output gap', 'firm'),
    VarDef('pi', 'Inflation', 'policy'),
    VarDef('i', 'Nominal interest rate', 'policy'),
    VarDef('g', 'Demand shock', 'exogenous'),
    VarDef('u', 'Cost-push shock', 'exogenous'),
    VarDef('v', 'Monetary policy shock', 'exogenous'),
  ],
  shocks: const [
    ShockDef('eg', 'Demand innovation'),
    ShockDef('eu', 'Cost-push innovation'),
    ShockDef('ev', 'Monetary policy innovation'),
  ],
  parameters: const [
    ParamDef(key: 'sigma', label: 'σ — risk aversion (IS slope)', min: 0.5, max: 5.0, defaultValue: 1.0, description: 'Inverse intertemporal elasticity of substitution.'),
    ParamDef(key: 'beta', label: 'β — discount factor', min: 0.90, max: 0.999, defaultValue: 0.99, description: 'Household subjective discount factor.'),
    ParamDef(key: 'kappa', label: 'κ — Phillips curve slope', min: 0.01, max: 0.5, defaultValue: 0.1275, description: 'Sensitivity of inflation to the output gap.'),
    ParamDef(key: 'phi_pi', label: 'φπ — Taylor inflation response', min: 1.01, max: 3.0, defaultValue: 1.5, description: 'Must exceed 1 for determinacy (Taylor principle).'),
    ParamDef(key: 'phi_y', label: 'φy — Taylor output response', min: 0.0, max: 1.0, defaultValue: 0.125, description: 'Policy response to the output gap.'),
    ParamDef(key: 'rho_g', label: 'ρg — demand persistence', min: 0.0, max: 0.98, defaultValue: 0.5, description: ''),
    ParamDef(key: 'rho_u', label: 'ρu — cost-push persistence', min: 0.0, max: 0.98, defaultValue: 0.5, description: ''),
    ParamDef(key: 'rho_v', label: 'ρv — MP shock persistence', min: 0.0, max: 0.98, defaultValue: 0.5, description: ''),
  ],
  builder: (p) {
    const n = 6;
    const Y = 0, PI = 1, I = 2, G = 3, U = 4, V = 5;
    final a = zeros(n, n), b = zeros(n, n), c = zeros(n, n), d = zeros(n, 3);
    final s = p['sigma']!, beta = p['beta']!, kappa = p['kappa']!;
    final phiPi = p['phi_pi']!, phiY = p['phi_y']!;
    // IS: E ygap+ + (1/σ)E pi+ - ygap - (1/σ) i + g = 0
    a[0][Y] = 1.0; a[0][PI] = 1.0 / s;
    b[0][Y] = -1.0; b[0][I] = -1.0 / s; b[0][G] = 1.0;
    // NKPC: β E pi+ - pi + κ ygap + u = 0
    a[1][PI] = beta;
    b[1][PI] = -1.0; b[1][Y] = kappa; b[1][U] = 1.0;
    // Taylor: -i + φπ pi + φy ygap + v = 0
    b[2][I] = -1.0; b[2][PI] = phiPi; b[2][Y] = phiY; b[2][V] = 1.0;
    // AR(1) shocks
    b[3][G] = 1.0; c[3][G] = -p['rho_g']!; d[3][0] = -1.0;
    b[4][U] = 1.0; c[4][U] = -p['rho_u']!; d[4][1] = -1.0;
    b[5][V] = 1.0; c[5][V] = -p['rho_v']!; d[5][2] = -1.0;
    return ModelMatrices(a, b, c, d);
  },
);

// --------------------------------------------------------------------------
// Real Business Cycle model (mirrors RBC_baseline / Hansen_1985).
// x = [y, c, l, i, rr, k, z] ; eps = [e_z]
// Validated: +1% TFP -> y,c,i,l up; investment most volatile, consumption
// smoothest; capital builds up then mean-reverts; spectral radius = ρ < 1.
// --------------------------------------------------------------------------
final ModelDef rbc = ModelDef(
  id: 'rbc',
  name: 'Real Business Cycle',
  reference: 'King & Rebelo (1999) / Hansen (1985); cf. DSGE_mod RBC_baseline',
  summary:
      'A frictionless real economy with capital accumulation and indivisible '
      'labour, driven by total-factor-productivity shocks. Reproduces the '
      'classic stylised facts: investment is the most volatile series, '
      'consumption the smoothest.',
  variables: const [
    VarDef('y', 'Output', 'firm'),
    VarDef('c', 'Consumption', 'household'),
    VarDef('l', 'Hours worked', 'household'),
    VarDef('i', 'Investment', 'firm'),
    VarDef('rr', 'Rental rate of capital', 'firm'),
    VarDef('k', 'Capital stock', 'firm'),
    VarDef('z', 'Total factor productivity', 'exogenous'),
  ],
  shocks: const [ShockDef('e_z', 'TFP innovation')],
  parameters: const [
    ParamDef(key: 'alpha', label: 'α — capital share', min: 0.20, max: 0.45, defaultValue: 0.33, description: 'Capital share of output.'),
    ParamDef(key: 'beta', label: 'β — discount factor', min: 0.95, max: 0.999, defaultValue: 0.99, description: 'Household discount factor.'),
    ParamDef(key: 'delta', label: 'δ — depreciation', min: 0.005, max: 0.10, defaultValue: 0.025, description: 'Quarterly capital depreciation rate.'),
    ParamDef(key: 'rho', label: 'ρ — TFP persistence', min: 0.0, max: 0.99, defaultValue: 0.95, description: 'Autocorrelation of the technology process.'),
  ],
  builder: (p) {
    const n = 7;
    const Y = 0, C = 1, L = 2, I = 3, RR = 4, K = 5, Z = 6;
    final alpha = p['alpha']!, beta = p['beta']!, delta = p['delta']!, rho = p['rho']!;
    final rhoK = 1.0 / beta - 1.0 + delta; // SS rental
    final yk = rhoK / alpha; // Y/K
    final iy = delta / yk; // I/Y
    final cy = 1.0 - iy; // C/Y
    final bp = beta * rhoK; // Euler weight on expected return
    final a = zeros(n, n), b = zeros(n, n), c = zeros(n, n), d = zeros(n, 1);
    // production
    b[0][Y] = 1.0; b[0][Z] = -1.0; c[0][K] = -alpha; b[0][L] = -(1.0 - alpha);
    // resource constraint
    b[1][Y] = 1.0; b[1][C] = -cy; b[1][I] = -iy;
    // intratemporal (labour): c = y - l
    b[2][C] = 1.0; b[2][Y] = -1.0; b[2][L] = 1.0;
    // capital law of motion
    b[3][K] = 1.0; c[3][K] = -(1.0 - delta); b[3][I] = -delta;
    // rental rate definition
    b[4][RR] = 1.0; b[4][Y] = -1.0; c[4][K] = 1.0;
    // Euler equation
    b[5][C] = 1.0; a[5][C] = -1.0; a[5][RR] = bp;
    // TFP process
    b[6][Z] = 1.0; c[6][Z] = -rho; d[6][0] = -1.0;
    return ModelMatrices(a, b, c, d);
  },
);

final List<ModelDef> modelLibrary = [newKeynesian3, rbc];

ModelDef? modelById(String id) {
  for (final m in modelLibrary) {
    if (m.id == id) return m;
  }
  return null;
}
