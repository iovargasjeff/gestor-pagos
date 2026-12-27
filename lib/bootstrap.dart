import 'package:sqflite/sqflite.dart' show DatabaseFactory;
import 'sqlite_repository.dart';
import 'store.dart';

Future<PaymentStore> openPaymentStore({
  DatabaseFactory? factory,
  String? path,
  bool singleInstance = true,
}) async {
  final repository = await SqlitePaymentRepository.open(
    factory: factory,
    path: path,
    singleInstance: singleInstance,
  );
  return PaymentStore.open(repository);
}
