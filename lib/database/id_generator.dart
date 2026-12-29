import 'dart:async';

import 'package:hive/hive.dart';
import 'hive_boxes.dart';

class IdGenerator {
  static void _persistCounter(String key, int value) {
    final settingsBox = Hive.box(HiveBoxes.settings);
    Zone.root.run(() {
      unawaited(settingsBox.put(key, value));
    });
  }

  static void _seedCounter(String key, int maxValue) {
    final settingsBox = Hive.box(HiveBoxes.settings);
    final existing = settingsBox.get(key, defaultValue: 0);
    if (maxValue > existing) {
      _persistCounter(key, maxValue);
    }
  }

  static String _generateId(String key, String prefix) {
    final settingsBox = Hive.box(HiveBoxes.settings);
    final nextNumber = (settingsBox.get(key, defaultValue: 0) as int) + 1;
    _persistCounter(key, nextNumber);
    return '$prefix-${nextNumber.toString().padLeft(4, '0')}';
  }

  /// Seeds the customer counter so the next ID continues from [maxValue].
  /// Called once on startup by [IdResolver].
  static void setInitialCustomerId(int maxValue) =>
      _seedCounter('customer_counter', maxValue);

  static String generateCustomerId() =>
      _generateId('customer_counter', 'CUST');

  /// Seeds the vehicle counter so the next ID continues from [maxValue].
  static void setInitialVehicleId(int maxValue) =>
      _seedCounter('vehicle_counter', maxValue);

  static String generateVehicleId() => _generateId('vehicle_counter', 'VEH');

  /// Seeds the item counter so the next ID continues from [maxValue].
  static void setInitialItemId(int maxValue) =>
      _seedCounter('item_counter', maxValue);

  static String generateItemId() => _generateId('item_counter', 'ITEM');

  /// Seeds the invoice counter so the next ID continues from [maxValue].
  static void setInitialInvoiceId(int maxValue) =>
      _seedCounter('invoice_counter', maxValue);

  static String generateInvoiceId() => _generateId('invoice_counter', 'INV');

  /// Seeds the quotation counter so the next ID continues from [maxValue].
  static void setInitialQuotationId(int maxValue) =>
      _seedCounter('quotation_counter', maxValue);

  static String generateQuotationId() =>
      _generateId('quotation_counter', 'QUO');

  /// Seeds the reminder counter so the next ID continues from [maxValue].
  static void setInitialReminderId(int maxValue) =>
      _seedCounter('reminder_counter', maxValue);

  static String generateReminderId() =>
      _generateId('reminder_counter', 'REM');

  /// Seeds the payment counter so the next ID continues from [maxValue].
  static void setInitialPaymentId(int maxValue) =>
      _seedCounter('payment_counter', maxValue);

  static String generatePaymentId() => _generateId('payment_counter', 'PAY');
}
