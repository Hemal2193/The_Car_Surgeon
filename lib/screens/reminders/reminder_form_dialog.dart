import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tcs/controllers/customer_controller.dart';
import 'package:tcs/controllers/invoice_controller.dart';
import 'package:tcs/controllers/reminder_controller.dart';
import 'package:tcs/controllers/vehicle_controller.dart';
import 'package:tcs/database/id_generator.dart';
import 'package:tcs/models/customer_model.dart';
import 'package:tcs/models/invoice_model.dart';
import 'package:tcs/models/reminder_model.dart';
import 'package:tcs/models/vehicle_model.dart';
import 'package:tcs/utils/responsive.dart';
import 'package:tcs/widgets/app_bottom_sheet.dart';
import 'package:tcs/widgets/app_selector.dart';
import 'package:tcs/widgets/app_text_field.dart';
import 'package:tcs/widgets/custom_button.dart';

/// Reusable modal form for creating or editing standalone and invoice-linked reminders.
///
/// Presents an [AppBottomSheet] on mobile and a centered [Dialog] on desktop.
class ReminderFormDialog extends StatefulWidget {
  final Reminder? reminder;
  final Customer? initialCustomer;
  final Vehicle? initialVehicle;
  final Invoice? initialInvoice;
  final ScrollController? scrollController;

  const ReminderFormDialog({
    super.key,
    this.reminder,
    this.initialCustomer,
    this.initialVehicle,
    this.initialInvoice,
    this.scrollController,
  });

  static Future<Reminder?> show({
    required BuildContext context,
    Reminder? reminder,
    Customer? initialCustomer,
    Vehicle? initialVehicle,
    Invoice? initialInvoice,
  }) {
    if (Responsive.isMobile(context)) {
      return AppBottomSheet.show<Reminder>(
        context: context,
        builder: (_) => ReminderFormDialog(
          reminder: reminder,
          initialCustomer: initialCustomer,
          initialVehicle: initialVehicle,
          initialInvoice: initialInvoice,
        ),
      );
    }

    return showDialog<Reminder>(
      context: context,
      builder: (_) => ReminderFormDialog(
        reminder: reminder,
        initialCustomer: initialCustomer,
        initialVehicle: initialVehicle,
        initialInvoice: initialInvoice,
      ),
    );
  }

  @override
  State<ReminderFormDialog> createState() => _ReminderFormDialogState();
}

class _ReminderFormDialogState extends State<ReminderFormDialog> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  Customer? _selectedCustomer;
  Vehicle? _selectedVehicle;
  Invoice? _selectedInvoice;
  late DateTime _selectedDate;

  int _vehicleSelectorVersion = 0;
  int _invoiceSelectorVersion = 0;

  String? _customerError;
  String? _vehicleError;
  String? _titleError;
  bool _isSaving = false;

  bool get _isEditing => widget.reminder != null;

  @override
  void initState() {
    super.initState();

    final customerCtrl = Get.find<CustomerController>();
    final vehicleCtrl = Get.find<VehicleController>();
    final invoiceCtrl = Get.find<InvoiceController>();

    final existing = widget.reminder;
    if (existing != null) {
      _selectedCustomer = customerCtrl.getCustomerById(existing.customerId);
      _selectedVehicle = vehicleCtrl.getVehicleById(existing.vehicleId);
      _selectedInvoice = existing.invoiceId == null
          ? null
          : invoiceCtrl.getInvoiceById(existing.invoiceId!);
      _titleController.text = existing.title;
      _notesController.text = existing.notes ?? '';
      _selectedDate = existing.dueDate;
    } else {
      _selectedCustomer = widget.initialCustomer;
      _selectedVehicle = widget.initialVehicle;
      _selectedInvoice = widget.initialInvoice;
      if (_selectedInvoice != null) {
        _selectedCustomer ??= customerCtrl.getCustomerById(
          _selectedInvoice!.customerId,
        );
        _selectedVehicle ??= vehicleCtrl.getVehicleById(
          _selectedInvoice!.vehicleId,
        );
      }
      _selectedDate = DateTime.now();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    return '$day-$month-${dt.year}';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;

    final title = _titleController.text.trim();
    setState(() {
      _customerError = _selectedCustomer == null
          ? 'Please select a customer'
          : null;
      _vehicleError = _selectedVehicle == null
          ? 'Please select a vehicle'
          : null;
      _titleError = title.isEmpty ? 'Please enter a reminder title' : null;
    });

    if (_customerError != null ||
        _vehicleError != null ||
        _titleError != null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final reminderCtrl = Get.find<ReminderController>();
      final notes = _notesController.text.trim();
      final notesValue = notes.isEmpty ? null : notes;

      if (_isEditing) {
        final existing = widget.reminder!;
        existing.customerId = _selectedCustomer!.customerId;
        existing.vehicleId = _selectedVehicle!.vehicleId;
        existing.invoiceId = _selectedInvoice?.invoiceId;
        existing.title = title;
        existing.dueDate = _selectedDate;
        existing.notes = notesValue;
        await reminderCtrl.updateReminder(existing);
        if (mounted) Navigator.of(context).pop(existing);
      } else {
        final created = Reminder(
          reminderId: IdGenerator.generateReminderId(),
          type: ReminderType.service,
          customerId: _selectedCustomer!.customerId,
          vehicleId: _selectedVehicle!.vehicleId,
          invoiceId: _selectedInvoice?.invoiceId,
          title: title,
          notes: notesValue,
          dueDate: _selectedDate,
        );
        await reminderCtrl.addReminder(created);
        if (mounted) Navigator.of(context).pop(created);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Responsive.isMobile(context)) {
      return AppBottomSheetContainer(
        scrollController: widget.scrollController,
        child: _buildFormContent(isDesktop: false),
      );
    }

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _buildFormContent(isDesktop: true),
        ),
      ),
    );
  }

  Widget _buildFormContent({required bool isDesktop}) {
    final customerCtrl = Get.find<CustomerController>();
    final vehicleCtrl = Get.find<VehicleController>();
    final invoiceCtrl = Get.find<InvoiceController>();

    final customers = customerCtrl.customers;
    final customerVehicles = _selectedCustomer == null
        ? const <Vehicle>[]
        : vehicleCtrl.vehicles
              .where((v) => v.customerId == _selectedCustomer!.customerId)
              .toList();

    final vehicleInvoices =
        (_selectedCustomer == null || _selectedVehicle == null)
        ? const <Invoice>[]
        : (invoiceCtrl.onlyInvoices
              .where(
                (inv) =>
                    inv.customerId == _selectedCustomer!.customerId &&
                    inv.vehicleId == _selectedVehicle!.vehicleId,
              )
              .toList()
            ..sort((a, b) => b.dateTime.compareTo(a.dateTime)));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _isEditing ? 'Edit Reminder' : 'New Reminder',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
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

        _label('Customer *'),
        const SizedBox(height: 6),
        AppSelector<Customer>(
          items: customers,
          initialItem: _selectedCustomer,
          hintText: 'Search & Select Customer',
          displayText: (c) => '${c.name} (${c.customerId})',
          searchText: (c) => '${c.name} ${c.contact1} ${c.customerId}',
          itemBuilder: (c) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(c.name, style: const TextStyle(fontWeight: FontWeight.w500)),
              Text(
                '${c.contact1} • ${c.customerId}',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
          onSelected: (customer) {
            setState(() {
              _selectedCustomer = customer;
              _selectedVehicle = null;
              _selectedInvoice = null;
              _vehicleSelectorVersion++;
              _invoiceSelectorVersion++;
              _customerError = null;
            });
          },
        ),
        if (_customerError != null) _errorText(_customerError!),

        const SizedBox(height: 14),
        _label('Vehicle *'),
        const SizedBox(height: 6),
        if (_selectedCustomer == null)
          _mutedBox('Select a customer first')
        else if (customerVehicles.isEmpty)
          _mutedBox('No vehicles found for selected customer')
        else
          AppSelector<Vehicle>(
            key: ValueKey('rem_vehicle_$_vehicleSelectorVersion'),
            items: customerVehicles,
            initialItem: _selectedVehicle,
            hintText: 'Search & Select Vehicle',
            displayText: (v) =>
                '${v.registrationNumber} (${v.make} ${v.model})',
            searchText: (v) =>
                '${v.registrationNumber} ${v.make} ${v.model} ${v.vehicleId}',
            itemBuilder: (v) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  v.registrationNumber,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  '${v.make} ${v.model}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
            onSelected: (vehicle) {
              setState(() {
                _selectedVehicle = vehicle;
                _selectedInvoice = null;
                _invoiceSelectorVersion++;
                _vehicleError = null;
              });
            },
          ),
        if (_vehicleError != null) _errorText(_vehicleError!),

        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _label('Invoice (Optional)'),
            if (_selectedInvoice != null)
              InkWell(
                onTap: () {
                  setState(() {
                    _selectedInvoice = null;
                    _invoiceSelectorVersion++;
                  });
                },
                child: const Text(
                  'Clear',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (_selectedCustomer == null || _selectedVehicle == null)
          _mutedBox('Select customer and vehicle first (optional)')
        else if (vehicleInvoices.isEmpty)
          _mutedBox('No invoices for selected vehicle (optional)')
        else
          AppSelector<Invoice>(
            key: ValueKey('rem_invoice_$_invoiceSelectorVersion'),
            items: vehicleInvoices,
            initialItem: _selectedInvoice,
            hintText: 'Search & Select Invoice (Optional)',
            displayText: (inv) => inv.invoiceId,
            searchText: (inv) =>
                '${inv.invoiceId} ${inv.grandTotal.toStringAsFixed(0)}',
            itemBuilder: (inv) => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  inv.invoiceId,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  '₹${inv.grandTotal.toStringAsFixed(0)}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
            onSelected: (invoice) {
              setState(() {
                _selectedInvoice = invoice;
              });
            },
          ),

        const SizedBox(height: 14),
        _label('Reminder Title *'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'e.g. Next Oil Change / Periodic Service',
          controller: _titleController,
          onChanged: (_) {
            if (_titleError != null) {
              setState(() => _titleError = null);
            }
          },
        ),
        if (_titleError != null) _errorText(_titleError!),

        const SizedBox(height: 14),
        Row(
          children: [
            _label('Reminder Date *'),
            const Spacer(),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black26),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatDate(_selectedDate),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.calendar_today,
                      size: 14,
                      color: Colors.grey.shade700,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),
        _label('Notes (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'Optional notes...',
          controller: _notesController,
          maxLines: 3,
        ),

        const SizedBox(height: 22),
        if (isDesktop)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              cButton(() => Navigator.of(context).pop(), 'Cancel', false),
              const SizedBox(width: 10),
              cButton(_save, _isEditing ? 'Update' : 'Save', true),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: cButton(
                  () => Navigator.of(context).pop(),
                  'Cancel',
                  false,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: cButton(_save, _isEditing ? 'Update' : 'Save', true),
              ),
            ],
          ),
      ],
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );
  }

  Widget _errorText(String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        message,
        style: const TextStyle(color: Colors.red, fontSize: 12),
      ),
    );
  }

  Widget _mutedBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
      ),
    );
  }
}
