import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:tcs/controllers/business_profile_controller.dart';
import 'package:tcs/controllers/customer_controller.dart';
import 'package:tcs/controllers/invoice_controller.dart';
import 'package:tcs/controllers/reminder_controller.dart';
import 'package:tcs/controllers/vehicle_controller.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:win32/win32.dart';

class WhatsappShare {
  static String _normalizeIndianPhone(String rawMobile) {
    String phone = rawMobile.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.startsWith('91') && phone.length > 10) {
      phone = phone.substring(phone.length - 10);
    } else if (phone.startsWith('0') && phone.length == 11) {
      phone = phone.substring(1);
    }
    return phone;
  }

  static Future<void> _launchWhatsapp(String rawMobile, String msg) async {
    if (rawMobile.trim().isEmpty) return;

    final phone = _normalizeIndianPhone(rawMobile);
    if (phone.isEmpty) return;

    final encodedMsg = Uri.encodeComponent(msg);

    if (Platform.isAndroid || Platform.isIOS) {
      await launchUrl(
        Uri.parse('https://wa.me/91$phone?text=$encodedMsg'),
        mode: LaunchMode.externalApplication,
      );
      return;
    }

    if (Platform.isWindows) {
      final whatsappUri = 'whatsapp://send?phone=91$phone&text=$encodedMsg';
      final operation = 'open'.toNativeUtf16();
      final file = whatsappUri.toNativeUtf16();

      int result = 0;
      try {
        result = ShellExecute(
          0,
          operation,
          file,
          nullptr,
          nullptr,
          SW_SHOWNORMAL,
        );
      } catch (_) {
        result = 0;
      } finally {
        calloc.free(operation);
        calloc.free(file);
      }

      if (result <= 32) {
        await launchUrl(
          Uri.parse('https://wa.me/91$phone?text=$encodedMsg'),
          mode: LaunchMode.externalApplication,
        );
      }
    }
  }

  static String _businessName() {
    if (Get.isRegistered<BusinessProfileController>()) {
      final name = Get.find<BusinessProfileController>()
          .activeProfile
          ?.garageName
          .trim();
      if (name != null && name.isNotEmpty) return name;
    }
    return 'our workshop';
  }

  static Future<void> reminderShare(String reminderId) async {
    final reminder = Get.find<ReminderController>().getReminderById(reminderId);
    if (reminder == null) return;

    final vehicle = Get.find<VehicleController>().getVehicleById(
      reminder.vehicleId,
    );
    if (vehicle == null) return;

    final customerCtrl = Get.find<CustomerController>();
    final customer =
        customerCtrl.getCustomerById(reminder.customerId) ??
        customerCtrl.getCustomerById(vehicle.customerId);
    if (customer == null) return;

    final businessName = _businessName();
    final msg =
        "Dear ${customer.name},\n\n"
        "The vehicle ${vehicle.make} ${vehicle.model} has an upcoming reminder for ${reminder.title}.\n\n"
        "Kindly visit $businessName.\n"
        "Thanks,\n"
        "$businessName";

    await _launchWhatsapp(customer.contact1, msg);
  }

  static Future<void> invoicePaymentReminder(String invoiceId) async {
    final invoice = Get.find<InvoiceController>().getInvoiceById(invoiceId);
    if (invoice == null) return;

    final customer = Get.find<CustomerController>().getCustomerById(
      invoice.customerId,
    );
    if (customer == null) return;

    final vehicle = Get.find<VehicleController>().getVehicleById(
      invoice.vehicleId,
    );
    if (vehicle == null) return;

    final businessName = _businessName();
    final msg =
        "Dear ${customer.name},\n\n"
        "This is a gentle reminder that payment for Invoice ${invoice.invoiceId} "
        "is still pending.\n\n"
        "Vehicle: ${vehicle.make} ${vehicle.model} (${vehicle.registrationNumber})\n"
        "Outstanding Amount: ₹${invoice.balanceAmount.toStringAsFixed(2)}\n\n"
        "Kindly visit $businessName or contact us to complete the payment.\n\n"
        "Thank you,\n"
        "$businessName";

    await _launchWhatsapp(customer.contact1, msg);
  }
}
