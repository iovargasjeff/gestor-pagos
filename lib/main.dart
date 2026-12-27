import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'design.dart';
import 'home.dart';
import 'bootstrap.dart';
import 'store.dart';
import 'device.dart';
import 'dart:io';

@pragma('vm:entry-point')
Future<void> backgroundPayments() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // El motor de los widgets abre su propia conexión y lee una copia en memoria.
    // Así no recupera ni cierra una transacción del motor de la pantalla.
    final store = await openPaymentStore(singleInstance: false);
    await store.close();
    await publish(store, background: true);
  } catch (_) {
    await device.invokeMethod('failed');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final store = await openPaymentStore();
    if (Platform.isAndroid) {
      store.addListener(() => publish(store));
      publish(store);
    }
    runApp(PaymentsApp(store: store));
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('No se pudo abrir la base local.'),
                TextButton(onPressed: main, child: const Text('Reintentar')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PaymentsApp extends StatelessWidget {
  final PaymentStore store;
  final DateTime? today;
  const PaymentsApp({super.key, required this.store, this.today});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Gestor de pagos',
    debugShowCheckedModeBanner: false,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: Colors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ink,
        surface: Colors.white,
        primary: ink,
        onPrimary: Colors.white,
      ),
      splashFactory: InkSparkle.splashFactory,
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: StadiumBorder(),
        backgroundColor: ink,
      ),
    ),
    home: Home(store: store, today: today),
  );
}
