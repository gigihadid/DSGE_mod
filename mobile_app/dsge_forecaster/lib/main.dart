import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'purchase/iap.dart';
import 'ui/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final purchases = PurchaseManager();
  // Fire and forget; the UI listens for entitlement changes.
  purchases.init();
  runApp(DsgeForecasterApp(purchases: purchases));
}

class DsgeForecasterApp extends StatelessWidget {
  final PurchaseManager purchases;
  const DsgeForecasterApp({super.key, required this.purchases});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider.value(value: purchases),
      ],
      child: MaterialApp(
        title: 'DSGE Forecaster',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF1F77B4),
          useMaterial3: true,
          brightness: Brightness.light,
        ),
        darkTheme: ThemeData(
          colorSchemeSeed: const Color(0xFF1F77B4),
          useMaterial3: true,
          brightness: Brightness.dark,
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
