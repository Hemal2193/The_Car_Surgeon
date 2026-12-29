import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/customer_model.dart';
import '../models/invoice_model.dart';
import '../models/item_model.dart';
import '../models/payment_model.dart';
import '../models/reminder_model.dart';
import '../models/vehicle_model.dart';
import '../services/auth_service.dart';
import 'hive_boxes.dart';
import 'id_generator.dart';

/// Resolves the max numeric ID from local Hive boxes and Supabase for each
/// entity type and seeds the [IdGenerator] counters.
class IdResolver {
  final SupabaseClient supabase = Supabase.instance.client;

  /// Seeds all [IdGenerator] counters from opened local Hive boxes so offline
  /// and post-sync ID generation never collides with existing records.
  static void seedFromLocalBoxes() {
    if (Hive.isBoxOpen(HiveBoxes.customers)) {
      final maxCustomer = _maxNumericId(
        Hive.box<Customer>(HiveBoxes.customers).values.map((c) => c.customerId),
        'CUST-',
      );
      if (maxCustomer > 0) IdGenerator.setInitialCustomerId(maxCustomer);
    }
    if (Hive.isBoxOpen(HiveBoxes.vehicles)) {
      final maxVehicle = _maxNumericId(
        Hive.box<Vehicle>(HiveBoxes.vehicles).values.map((v) => v.vehicleId),
        'VEH-',
      );
      if (maxVehicle > 0) IdGenerator.setInitialVehicleId(maxVehicle);
    }
    if (Hive.isBoxOpen(HiveBoxes.items)) {
      final maxItem = _maxNumericId(
        Hive.box<Item>(HiveBoxes.items).values.map((i) => i.itemId),
        'ITEM-',
      );
      if (maxItem > 0) IdGenerator.setInitialItemId(maxItem);
    }
    if (Hive.isBoxOpen(HiveBoxes.invoices)) {
      final invoiceIds =
          Hive.box<Invoice>(HiveBoxes.invoices).values.map((i) => i.invoiceId);
      final maxInvoice = _maxNumericId(invoiceIds, 'INV-');
      if (maxInvoice > 0) IdGenerator.setInitialInvoiceId(maxInvoice);

      final maxQuotation = _maxNumericId(invoiceIds, 'QUO-');
      if (maxQuotation > 0) IdGenerator.setInitialQuotationId(maxQuotation);
    }
    if (Hive.isBoxOpen(HiveBoxes.reminders)) {
      final maxReminder = _maxNumericId(
        Hive.box<Reminder>(HiveBoxes.reminders).values.map((r) => r.reminderId),
        'REM-',
      );
      if (maxReminder > 0) IdGenerator.setInitialReminderId(maxReminder);
    }
    if (Hive.isBoxOpen(HiveBoxes.payments)) {
      final maxPayment = _maxNumericId(
        Hive.box<Payment>(HiveBoxes.payments).values.map((p) => p.paymentId),
        'PAY-',
      );
      if (maxPayment > 0) IdGenerator.setInitialPaymentId(maxPayment);
    }
  }

  /// Fetches the max numeric ID for all entity types from Supabase (in parallel
  /// with a timeout) and seeds the [IdGenerator] counters from both local Hive
  /// and Supabase.
  static Future<void> seedAllGenerators() async {
    seedFromLocalBoxes();

    if (!AuthService.isLoggedIn) return;

    final resolver = IdResolver();
    final results = await Future.wait<int?>([
      resolver._resolveMax('customers', 'customer_id', 'CUST-'),
      resolver._resolveMax('vehicles', 'vehicle_id', 'VEH-'),
      resolver._resolveMax('items', 'item_id', 'ITEM-'),
      resolver._resolveMax('invoices', 'invoice_id', 'INV-'),
      resolver._resolveMax('reminders', 'reminder_id', 'REM-'),
      resolver._resolveMax('payments', 'payment_id', 'PAY-'),
      resolver._resolveMax('invoices', 'invoice_id', 'QUO-'),
    ]);

    if (results[0] != null) IdGenerator.setInitialCustomerId(results[0]!);
    if (results[1] != null) IdGenerator.setInitialVehicleId(results[1]!);
    if (results[2] != null) IdGenerator.setInitialItemId(results[2]!);
    if (results[3] != null) IdGenerator.setInitialInvoiceId(results[3]!);
    if (results[4] != null) IdGenerator.setInitialReminderId(results[4]!);
    if (results[5] != null) IdGenerator.setInitialPaymentId(results[5]!);
    if (results[6] != null) IdGenerator.setInitialQuotationId(results[6]!);
  }

  static int _maxNumericId(Iterable<String> ids, String prefix) {
    int maxNumber = 0;
    for (final id in ids) {
      if (id.startsWith(prefix)) {
        final numericPart = id.substring(prefix.length);
        final number = int.tryParse(numericPart);
        if (number != null && number > maxNumber) {
          maxNumber = number;
        }
      }
    }
    return maxNumber;
  }

  /// Queries Supabase for all IDs in the given [table] and [column],
  /// parses the numeric portion after [prefix], and returns the highest value.
  ///
  /// Returns `null` if the table is empty, offline, or on error (Hive fallback).
  Future<int?> _resolveMax(String table, String column, String prefix) async {
    try {
      final response = await supabase
          .from(table)
          .select(column)
          .timeout(const Duration(seconds: 5));

      if (response.isEmpty) return null;

      return _maxNumericId(
        response.map((row) => row[column]?.toString() ?? ''),
        prefix,
      );
    } catch (e) {
      debugPrint('IdResolver error for $table: $e');
      return null;
    }
  }
}
