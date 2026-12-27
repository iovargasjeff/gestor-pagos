import 'package:flutter/foundation.dart';
import 'domain.dart';
import 'repository.dart';

class PaymentStore extends ChangeNotifier {
  PaymentStore._(this._repository, this._snapshot);
  final PaymentRepository _repository;
  PaymentSnapshot _snapshot;

  Ledger get data => _snapshot.data;
  String get currency => _snapshot.currency;
  bool get hasSamples => data.services.any((s) => s.sample);

  static Future<PaymentStore> open(PaymentRepository repository) async {
    try {
      return PaymentStore._(repository, await repository.read());
    } catch (_) {
      await repository.close();
      rethrow;
    }
  }

  Future<T> _write<T>(Future<T> Function() mutation) async {
    final result = await mutation();
    _snapshot = await _repository.read();
    notifyListeners();
    return result;
  }

  Future<void> select(String code) => _write(() => _repository.select(code));
  Future<void> add(Service s, {int? firstAmount}) =>
      _write(() => _repository.add(s, firstAmount: firstAmount));
  Future<void> reschedule(Charge c, DateTime date) {
    final day = dateOnly(date);
    if (day.year < 1900 || day.year > 2200) {
      throw ArgumentError('Fecha fuera del calendario');
    }
    return _write(() => _repository.reschedule(c, day));
  }

  Future<MonthlyDateEdit?> rescheduleMonthly(Charge c, DateTime date) {
    if (!c.canChangeMonthlyDayOn(date) ||
        date.year < 1900 ||
        date.year > 2200) {
      throw ArgumentError('Fecha mensual no válida');
    }
    return _write(() => _repository.rescheduleMonthly(c, dateOnly(date)));
  }

  Future<bool> undoMonthlyDate(MonthlyDateEdit edit) =>
      _write(() => _repository.undoMonthlyDate(edit));

  Future<void> changeRate(Charge c, int? amount) =>
      _write(() => _repository.changeRate(c, amount));
  Future<void> record(Charge c, {int? amount, bool? paid}) =>
      _write(() => _repository.record(c, amount: amount, paid: paid));
  Future<void> status(Service s, Status target) =>
      _write(() => _repository.status(s, target));
  Future<void> delete(Service s) => _write(() => _repository.delete(s));
  Future<void> clearSamples() => _write(_repository.clearSamples);
  Future<void> examples(DateTime today) =>
      _write(() => _repository.examples(today));
  Future<void> restore(PaymentSnapshot snapshot) =>
      _write(() => _repository.replace(snapshot));
  Future<void> close() => _repository.close();
}
