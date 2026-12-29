import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tcs/controllers/customer_controller.dart';
import 'package:tcs/controllers/invoice_controller.dart';
import 'package:tcs/controllers/payment_controller.dart';
import 'package:tcs/controllers/vehicle_controller.dart';
import 'package:tcs/database/id_generator.dart';
import 'package:tcs/models/invoice_model.dart';
import 'package:tcs/models/invoice_payment_status.dart';
import 'package:tcs/models/payment_model.dart';
import 'package:tcs/widgets/delete_confirmation_dialog.dart';
import 'package:tcs/widgets/my_snackbar.dart';

import 'app_text_field.dart';
import 'custom_button.dart';

/// A reusable payment collection and editing dialog.
///
/// [initialInvoice] – when provided (inside an invoice), the dialog shows
/// payment summary directly without a search bar.
///
/// [initialPayment] – when provided, opens in edit mode pre-filled with the
/// existing payment details and updates it on save.
///
/// When both are null, a search bar appears so the user can find an invoice.
class PaymentCollectionDialog extends StatefulWidget {
  final Invoice? initialInvoice;
  final Payment? initialPayment;

  const PaymentCollectionDialog({
    super.key,
    this.initialInvoice,
    this.initialPayment,
  });

  /// Convenience method to show the dialog for collecting or editing a payment.
  static Future<void> show({
    required BuildContext context,
    Invoice? initialInvoice,
    Payment? initialPayment,
  }) {
    return showDialog(
      context: context,
      builder: (_) => PaymentCollectionDialog(
        initialInvoice: initialInvoice,
        initialPayment: initialPayment,
      ),
    );
  }

  /// Shows a confirmation dialog before soft-deleting a payment and syncing.
  static Future<void> confirmDelete({
    required BuildContext context,
    required Payment payment,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => DeleteConfirmationDialog(
        title: 'Delete Payment',
        message:
            'Are you sure you want to delete payment ${payment.paymentId} (₹${payment.amount.toStringAsFixed(2)})?',
        onDelete: () async {
          await Get.find<PaymentController>().deletePayment(payment.paymentId);
          MySnackbar.show(
            title: 'Deleted',
            message: 'Payment ${payment.paymentId} deleted successfully',
            type: SnackbarType.success,
          );
        },
      ),
    );
  }

  @override
  State<PaymentCollectionDialog> createState() =>
      _PaymentCollectionDialogState();
}

class _PaymentCollectionDialogState extends State<PaymentCollectionDialog> {
  final paymentCtrl = Get.find<PaymentController>();
  final invoiceCtrl = Get.find<InvoiceController>();
  final customerCtrl = Get.find<CustomerController>();
  final vehicleCtrl = Get.find<VehicleController>();

  static const List<String> _paymentModes = [
    'Cash',
    'UPI',
    'Bank Transfer',
    'Cheque',
    'Card',
    'Net Banking',
  ];

  final amountController = TextEditingController();
  final notesController = TextEditingController();
  final searchController = TextEditingController();
  String selectedMode = 'Cash';
  DateTime paymentDate = DateTime.now();

  Invoice? _selectedInvoice;
  String _searchQuery = '';

  bool get _isEditing => widget.initialPayment != null;

  @override
  void initState() {
    super.initState();
    final editingPayment = widget.initialPayment;
    if (editingPayment != null) {
      _selectedInvoice =
          widget.initialInvoice ??
          invoiceCtrl.getInvoiceById(editingPayment.invoiceId);
      amountController.text = editingPayment.amount.toStringAsFixed(2);
      selectedMode = editingPayment.mode;
      paymentDate = editingPayment.dateTime;
      notesController.text = editingPayment.notes ?? '';
    } else if (widget.initialInvoice != null) {
      _selectedInvoice = widget.initialInvoice;
    }
  }

  @override
  void dispose() {
    amountController.dispose();
    notesController.dispose();
    searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Search & Suggestions
  // ---------------------------------------------------------------------------
  List<_SearchResult> _buildAllResults() {
    // Only invoices (not quotations) can collect payments, newest first.
    final invoices = invoiceCtrl.onlyInvoices.toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    return invoices.map((inv) {
      final customer = customerCtrl.getCustomerById(inv.customerId);
      final vehicle = vehicleCtrl.getVehicleById(inv.vehicleId);

      return _SearchResult(
        invoice: inv,
        customerName: customer?.name ?? 'Unknown',
        registrationNumber: vehicle?.registrationNumber ?? 'Unknown',
        phone: customer?.contact1 ?? '',
        invoiceId: inv.invoiceId,
      );
    }).toList();
  }

  List<_SearchResult> _suggestedResults(List<_SearchResult> allResults) {
    return allResults.where((r) {
      return r.invoice.paymentStatus != InvoicePaymentStatus.paid &&
          r.invoice.balanceAmount > 0.005;
    }).toList();
  }

  List<_SearchResult> _matchingResults(List<_SearchResult> allResults) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return allResults.where((r) {
      return r.customerName.toLowerCase().contains(q) ||
          r.registrationNumber.toLowerCase().contains(q) ||
          r.invoiceId.toLowerCase().contains(q) ||
          r.phone.contains(q);
    }).toList();
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
    });
  }

  void _selectResult(_SearchResult result) {
    setState(() {
      _selectedInvoice = result.invoice;
      _searchQuery = '';
      searchController.clear();
      amountController.clear();
    });
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 700;

    return GetBuilder<InvoiceController>(
      builder: (_) {
        final invoice = _selectedInvoice == null
            ? null
            : (invoiceCtrl.getInvoiceById(_selectedInvoice!.invoiceId) ??
                  _selectedInvoice);
        final hasInvoice = invoice != null;
        final isSearching = _searchQuery.trim().isNotEmpty;

        final List<_SearchResult> allResults =
            (widget.initialInvoice == null && !_isEditing)
            ? _buildAllResults()
            : const [];
        final suggestedResults = isSearching
            ? const <_SearchResult>[]
            : _suggestedResults(allResults);
        final filteredResults = isSearching
            ? _matchingResults(allResults)
            : const <_SearchResult>[];

        double totalCollected = 0.0;
        double otherCollected = 0.0;
        if (invoice != null) {
          final payments = paymentCtrl.getPaymentsByInvoiceId(
            invoice.invoiceId,
          );
          for (final p in payments) {
            totalCollected += p.amount;
            if (!_isEditing ||
                p.paymentId != widget.initialPayment!.paymentId) {
              otherCollected += p.amount;
            }
          }
        }

        final double maxAllowedAmount = invoice == null
            ? 0.0
            : (invoice.grandTotal -
                      invoice.advanceAmount -
                      invoice.discount -
                      otherCollected)
                  .clamp(0.0, double.infinity);

        final availableModes = _paymentModes.contains(selectedMode)
            ? _paymentModes
            : [..._paymentModes, selectedMode];

        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 24 : 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isDesktop ? 500 : double.infinity,
              maxHeight: 700,
            ),
            child: ScrollConfiguration(
              behavior: const ScrollBehavior().copyWith(scrollbars: false),
              child: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.all(isDesktop ? 20 : 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ==========================================================
                      // HEADER
                      // ==========================================================
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _isEditing ? "Edit Payment" : "Collect Payment",
                            style: TextStyle(
                              fontSize: isDesktop ? 20 : 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // ==========================================================
                      // SEARCH BAR & SUGGESTIONS (only when no initial invoice and not editing)
                      // ==========================================================
                      if (widget.initialInvoice == null && !_isEditing) ...[
                        AppTextField(
                          hintText:
                              "Search by Name, Invoice ID, Reg No, Phone...",
                          controller: searchController,
                          onChanged: _onSearchChanged,
                        ),

                        const SizedBox(height: 12),

                        if (isSearching) ...[
                          if (filteredResults.isNotEmpty)
                            _buildInvoiceList(filteredResults)
                          else
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Text(
                                  "No invoices found",
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                              ),
                            ),
                        ] else if (!hasInvoice) ...[
                          Text(
                            "Suggested Invoices",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (suggestedResults.isNotEmpty)
                            _buildInvoiceList(suggestedResults)
                          else
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Text(
                                  "No pending invoices",
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                              ),
                            ),
                        ],
                      ],

                      const SizedBox(height: 20),

                      // ==========================================================
                      // PAYMENT SUMMARY (shown only when an invoice is selected)
                      // ==========================================================
                      if (hasInvoice)
                        _buildPaymentSummary(invoice, totalCollected),

                      const SizedBox(height: 20),

                      // ==========================================================
                      // FORM FIELDS (only when invoice selected)
                      // ==========================================================
                      if (hasInvoice) ...[
                        // ---- AMOUNT ----
                        Row(
                          children: [
                            const Text(
                              "Payment Amount",
                              style: TextStyle(fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(width: 10),
                            InkWell(
                              onTap: () {
                                amountController.text = maxAllowedAmount
                                    .toStringAsFixed(2);
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.grey.shade400,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    "Full Payment",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),

                        AppTextField(
                          hintText: "Enter payment amount",
                          controller: amountController,
                          keyboardType: TextInputType.number,
                        ),

                        const SizedBox(height: 16),

                        // ---- PAYMENT MODE ----
                        const Text(
                          "Payment Mode",
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),

                        const SizedBox(height: 8),

                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade400),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: selectedMode,
                              isExpanded: true,
                              items: availableModes
                                  .map(
                                    (mode) => DropdownMenuItem(
                                      value: mode,
                                      child: Text(mode),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() {
                                    selectedMode = value;
                                  });
                                }
                              },
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ---- DATE ----
                        const Text(
                          "Payment Date",
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),

                        const SizedBox(height: 8),

                        InkWell(
                          onTap: () async {
                            final now = DateTime.now();
                            final today = DateTime(
                              now.year,
                              now.month,
                              now.day,
                            );
                            final paymentDay = DateTime(
                              paymentDate.year,
                              paymentDate.month,
                              paymentDate.day,
                            );
                            final thirtyDaysAgo = today.subtract(
                              const Duration(days: 30),
                            );
                            final firstDate = paymentDay.isBefore(thirtyDaysAgo)
                                ? paymentDay
                                : thirtyDaysAgo;
                            final lastDate = paymentDay.isAfter(today)
                                ? paymentDay
                                : today;

                            final picked = await showDatePicker(
                              context: context,
                              initialDate: paymentDay,
                              firstDate: firstDate,
                              lastDate: lastDate,
                            );

                            if (picked != null) {
                              setState(() {
                                paymentDate = picked;
                              });
                            }
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade400),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              "${paymentDate.day.toString().padLeft(2, '0')}-"
                              "${paymentDate.month.toString().padLeft(2, '0')}-"
                              "${paymentDate.year}",
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ---- NOTES ----
                        const Text(
                          "Notes",
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),

                        const SizedBox(height: 8),

                        AppTextField(
                          hintText: "Notes (optional)",
                          controller: notesController,
                          maxLines: 2,
                        ),

                        const SizedBox(height: 24),

                        // ---- ACTION BUTTONS ----
                        Row(
                          children: [
                            Expanded(
                              child: cButton(
                                () {
                                  Navigator.pop(context);
                                },
                                "Cancel",
                                false,
                              ),
                            ),

                            const SizedBox(width: 12),

                            Expanded(
                              child: cButton(
                                () async {
                                  final amount = double.tryParse(
                                    amountController.text.trim(),
                                  );

                                  if (amount == null || amount <= 0) {
                                    MySnackbar.show(
                                      title: "Error",
                                      message: "Please enter a valid amount",
                                      type: SnackbarType.error,
                                      context: context,
                                    );
                                    return;
                                  }

                                  if (amount > maxAllowedAmount + 0.01) {
                                    MySnackbar.show(
                                      title: "Overpayment",
                                      message:
                                          "Amount cannot exceed remaining payable balance of ₹${maxAllowedAmount.toStringAsFixed(2)}",
                                      type: SnackbarType.error,
                                      context: context,
                                    );
                                    return;
                                  }

                                  final trimmedNotes = notesController.text
                                      .trim();
                                  final normalizedNotes = trimmedNotes.isEmpty
                                      ? null
                                      : trimmedNotes;

                                  if (_isEditing) {
                                    final updatedPayment = Payment(
                                      paymentId:
                                          widget.initialPayment!.paymentId,
                                      invoiceId:
                                          widget.initialPayment!.invoiceId,
                                      dateTime: paymentDate,
                                      mode: selectedMode,
                                      amount: amount,
                                      notes: normalizedNotes,
                                    );
                                    await paymentCtrl.updatePayment(
                                      updatedPayment,
                                    );
                                  } else {
                                    final payment = Payment(
                                      paymentId:
                                          IdGenerator.generatePaymentId(),
                                      invoiceId: invoice.invoiceId,
                                      dateTime: paymentDate,
                                      mode: selectedMode,
                                      amount: amount,
                                      notes: normalizedNotes,
                                    );
                                    await paymentCtrl.addPayment(payment);
                                  }

                                  if (context.mounted) {
                                    Navigator.pop(context);
                                  }

                                  MySnackbar.show(
                                    title: "Success",
                                    message: _isEditing
                                        ? "Payment updated successfully"
                                        : "Payment collected successfully",
                                    type: SnackbarType.success,
                                  );
                                },
                                _isEditing ? "Update" : "Collect",
                                true,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInvoiceList(List<_SearchResult> items) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 220),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemCount: items.length,
        separatorBuilder: (_, _) =>
            Divider(height: 1, color: Colors.grey.shade200),
        itemBuilder: (context, index) {
          final r = items[index];
          final status = r.invoice.paymentStatus;
          final balanceAmount = r.invoice.balanceAmount < 0
              ? 0.0
              : r.invoice.balanceAmount;
          return InkWell(
            onTap: () => _selectResult(r),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.invoiceId,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${r.registrationNumber}  ${r.customerName}",
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        "₹${balanceAmount.toStringAsFixed(2)}",
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: status.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          status.label,
                          style: TextStyle(
                            fontSize: 10,
                            color: status.color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPaymentSummary(Invoice invoice, double totalCollected) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            invoice.invoiceId,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),

          Text("Grand Total: ₹${invoice.grandTotal.toStringAsFixed(2)}"),

          const SizedBox(height: 4),

          Text("Advance: ₹${invoice.advanceAmount.toStringAsFixed(2)}"),

          const SizedBox(height: 4),

          Text("Discount: ₹${invoice.discount.toStringAsFixed(2)}"),
          const SizedBox(height: 4),

          Text("Collected: ₹${totalCollected.toStringAsFixed(2)}"),

          const Divider(height: 20),

          Text(
            "Balance: ₹${(invoice.balanceAmount).toStringAsFixed(2)}",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

/// Internal model for search results.
class _SearchResult {
  final Invoice invoice;
  final String customerName;
  final String registrationNumber;
  final String phone;
  final String invoiceId;

  _SearchResult({
    required this.invoice,
    required this.customerName,
    required this.registrationNumber,
    required this.phone,
    required this.invoiceId,
  });
}
