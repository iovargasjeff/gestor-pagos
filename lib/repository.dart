import 'domain.dart';

typedef PaymentSnapshot = ({Ledger data, String currency});
typedef MonthlyDateEdit = ({
  ChargeKey key,
  int day,
  List<MonthlyDay> previousRules,
  DateTime? previousMove,
  Map<String, DateTime> preservedDates,
});

abstract interface class PaymentRepository {
  Future<PaymentSnapshot> read();
  Future<void> select(String code);
  Future<void> add(Service s, {int? firstAmount});
  Future<void> reschedule(Charge c, DateTime date);
  Future<MonthlyDateEdit?> rescheduleMonthly(Charge c, DateTime date);
  Future<bool> undoMonthlyDate(MonthlyDateEdit edit);
  Future<void> changeRate(Charge c, int? amount);
  Future<void> record(Charge c, {int? amount, bool? paid});
  Future<void> status(Service s, Status target);
  Future<void> delete(Service s);
  Future<void> clearSamples();
  Future<void> examples(DateTime today);
  Future<void> replace(PaymentSnapshot snapshot);
  Future<void> close();
}
