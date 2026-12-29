import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tcs/controllers/customer_controller.dart';
import 'package:tcs/controllers/invoice_controller.dart';
import 'package:tcs/controllers/reminder_controller.dart';
import 'package:tcs/controllers/vehicle_controller.dart';
import 'package:tcs/models/invoice_model.dart';
import 'package:tcs/models/reminder_model.dart';
import 'package:tcs/screens/invoices/invoice_preview_screen.dart';
import 'package:tcs/screens/reminders/reminder_form_dialog.dart';
import 'package:tcs/services/whatsapp_share.dart';
import 'package:tcs/utils/responsive.dart';
import 'package:tcs/widgets/app_bottom_sheet.dart';
import 'package:tcs/widgets/custom_button.dart';

/// Displays full details and quick actions for a reminder.
///
/// Used when opening standalone reminders (where `invoiceId` is null or
/// points to a deleted invoice) or when viewing any reminder's details.
class ReminderDetailsDialog extends StatelessWidget {
  final String reminderId;

  const ReminderDetailsDialog({super.key, required this.reminderId});

  /// Returns the linked [Invoice] when [reminder.invoiceId] exists locally,
  /// or `null` for standalone / orphaned reminders.
  static Invoice? resolveLinkedInvoice(Reminder reminder) {
    final invoiceId = reminder.invoiceId;
    if (invoiceId == null) return null;
    return Get.find<InvoiceController>().getInvoiceById(invoiceId);
  }

  /// Opens reminder details for any reminder, whether invoice-linked or standalone.
  static void openForReminder({
    required BuildContext context,
    required Reminder reminder,
  }) {
    show(context: context, reminderId: reminder.reminderId);
  }

  static Future<void> show({
    required BuildContext context,
    required String reminderId,
  }) {
    if (Responsive.isMobile(context)) {
      return AppBottomSheet.show(
        context: context,
        builder: (_) => ReminderDetailsDialog(reminderId: reminderId),
      );
    }

    return showDialog(
      context: context,
      builder: (_) => ReminderDetailsDialog(reminderId: reminderId),
    );
  }

  (Color, String) _urgency(Reminder reminder) {
    if (reminder.completed) return (Colors.green, 'Done');

    final now = DateTime.now();
    final due = reminder.dueDate;
    if (due.isBefore(now)) return (Colors.red, 'Overdue');

    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final endOfWeek = startOfWeek.add(const Duration(days: 7));
    if (!due.isBefore(startOfWeek) && due.isBefore(endOfWeek)) {
      return (Colors.orange, 'This Week');
    }

    final startOfMonth = DateTime(now.year, now.month, 1);
    final startOfNextMonth = DateTime(now.year, now.month + 1, 1);
    if (!due.isBefore(startOfMonth) && due.isBefore(startOfNextMonth)) {
      return (Colors.blue, 'This Month');
    }

    return (Colors.blue, 'Coming Month');
  }

  String _formatDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    return '$day-$month-${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (Responsive.isMobile(context)) {
      return AppBottomSheetContainer(
        child: _buildBody(context, isDesktop: false),
      );
    }

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _buildBody(context, isDesktop: true),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, {required bool isDesktop}) {
    return GetBuilder<ReminderController>(
      builder: (reminderCtrl) {
        final reminder = reminderCtrl.getReminderById(reminderId);
        if (reminder == null) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Reminder no longer exists.'),
              const SizedBox(height: 16),
              cButton(() => Navigator.of(context).pop(), 'Close', false),
            ],
          );
        }

        final customer = Get.find<CustomerController>().getCustomerById(
          reminder.customerId,
        );
        final vehicle = Get.find<VehicleController>().getVehicleById(
          reminder.vehicleId,
        );
        final invoice = reminder.invoiceId == null
            ? null
            : Get.find<InvoiceController>().getInvoiceById(reminder.invoiceId!);

        final (statusColor, statusLabel) = _urgency(reminder);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reminder.title,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          decoration: reminder.completed
                              ? TextDecoration.lineThrough
                              : null,
                          color: reminder.completed
                              ? Colors.grey.shade600
                              : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isDesktop)
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const Divider(height: 1),
            const SizedBox(height: 14),

            _detailRow(
              Icons.calendar_today_outlined,
              'Due Date',
              _formatDate(reminder.dueDate),
            ),
            _detailRow(
              Icons.person_outline,
              'Customer',
              customer != null
                  ? (customer.contact1.isNotEmpty
                        ? '${customer.name} (${customer.contact1})'
                        : customer.name)
                  : 'Unknown Customer',
            ),
            _detailRow(
              Icons.directions_car_outlined,
              'Vehicle',
              vehicle != null
                  ? '${vehicle.make} ${vehicle.model} • ${vehicle.registrationNumber}'
                  : 'Unknown Vehicle',
            ),
            if (invoice != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Linked Invoice',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            invoice.invoiceId,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        Get.to(
                          () => InvoicePreviewScreen(
                            invoiceId: invoice.invoiceId,
                          ),
                        );
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.black,
                      ),
                      child: const Text('View Invoice'),
                    ),
                  ],
                ),
              ),
            if (reminder.notes != null && reminder.notes!.trim().isNotEmpty)
              _detailRow(Icons.notes_outlined, 'Notes', reminder.notes!.trim()),

            const SizedBox(height: 16),
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _actionButton(
                        onPressed: () => ReminderFormDialog.show(
                          context: context,
                          reminder: reminder,
                        ),
                        icon: Icons.edit_outlined,
                        label: 'Edit',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _actionButton(
                        onPressed: () =>
                            reminderCtrl.toggleCompleted(reminder.reminderId),
                        icon: reminder.completed ? Icons.refresh : Icons.check,
                        label: reminder.completed ? 'Reopen' : 'Mark as Done',
                        foregroundColor: Colors.blue.shade700,
                        borderColor: Colors.blue.shade200,
                        iconColor: Colors.blue.shade700,
                        iconBackgroundColor: Colors.blue.shade50,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _actionButton(
                        onPressed: () =>
                            WhatsappShare.reminderShare(reminder.reminderId),
                        icon: Icons.share_outlined,
                        label: 'WhatsApp',
                        foregroundColor: Colors.green.shade700,
                        borderColor: Colors.green.shade200,
                        iconColor: Colors.green.shade700,
                        iconBackgroundColor: Colors.green.shade50,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _actionButton(
                        onPressed: () async {
                          await reminderCtrl.deleteReminder(
                            reminder.reminderId,
                          );
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        icon: Icons.delete_outline,
                        label: 'Delete',
                        foregroundColor: Colors.red.shade700,
                        borderColor: Colors.red.shade200,
                        iconColor: Colors.red.shade700,
                        iconBackgroundColor: Colors.red.shade50,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _actionButton({
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    Color foregroundColor = Colors.black,
    Color? borderColor,
    Color iconColor = Colors.black,
    Color? iconBackgroundColor,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: foregroundColor,
        side: BorderSide(color: borderColor ?? Colors.grey.shade300),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: iconBackgroundColor ?? Colors.grey.shade200,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: iconColor),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade700),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
