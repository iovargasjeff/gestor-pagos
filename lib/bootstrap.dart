import 'package:sqflite/sqflite.dart' show DatabaseFactory;
import 'sqlite_repository.dart';
import 'store.dart';

Future<PaymentStore> openPaymentStore({
  DatabaseFactory? factory,
  String? path,
}) async {
  final repository = await SqlitePaymentRepository.open(
    factory: factory,
    path: path,
  );
  return PaymentStore.open(repository);
}
