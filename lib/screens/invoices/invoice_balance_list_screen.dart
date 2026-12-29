import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tcs/controllers/customer_controller.dart';
import 'package:tcs/controllers/invoice_controller.dart';
import 'package:tcs/controllers/payment_controller.dart';
import 'package:tcs/controllers/vehicle_controller.dart';
import 'package:tcs/models/invoice_model.dart';
import 'package:tcs/models/invoice_payment_status.dart';
import 'package:tcs/screens/invoices/create_invoice_screen.dart';
import 'package:tcs/screens/invoices/invoice_preview_screen.dart';
import 'package:tcs/services/whatsapp_share.dart';
import 'package:tcs/utils/billing_document_type.dart';
import 'package:tcs/utils/responsive.dart';
import 'package:tcs/widgets/app_popup_menu.dart';
import 'package:tcs/widgets/app_titlebar.dart';
import 'package:tcs/widgets/delete_confirmation_dialog.dart';
import 'package:tcs/widgets/erp_mobile_tile.dart';

enum InvoiceBalanceFilter { collected, outstanding }

/// Displays invoices filtered by collected payments or outstanding balances.
class InvoiceBalanceListScreen extends StatefulWidget {
  final InvoiceBalanceFilter filter;

  const InvoiceBalanceListScreen({super.key, required this.filter});

  @override
  State<InvoiceBalanceListScreen> createState() =>
      _InvoiceBalanceListScreenState();
}

class _InvoiceBalanceListScreenState extends State<InvoiceBalanceListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  bool get _isCollected => widget.filter == InvoiceBalanceFilter.collected;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = (dt.year % 100).toString().padLeft(2, '0');
    return '$day-$month-$year';
  }

  double _relevantAmount(Invoice inv, PaymentController paymentCtrl) {
    if (_isCollected) {
      return inv.advanceAmount +
          paymentCtrl.getPaidAmountByInvoice(inv.invoiceId);
    }
    return inv.balanceAmount > 0 ? inv.balanceAmount : 0.0;
  }

  List<Invoice> _filteredInvoices(
    InvoiceController invoiceCtrl,
    PaymentController paymentCtrl,
    CustomerController customerCtrl,
    VehicleController vehicleCtrl,
  ) {
    final list = invoiceCtrl.onlyInvoices.where((inv) {
      final amount = _relevantAmount(inv, paymentCtrl);
      if (amount <= 0.005) return false;

      if (_searchQuery.isEmpty) return true;
      final customerName =
          customerCtrl.getCustomerById(inv.customerId)?.name.toLowerCase() ??
          '';
      final vehicleReg =
          vehicleCtrl
              .getVehicleById(inv.vehicleId)
              ?.registrationNumber
              .toLowerCase() ??
          '';
      return inv.invoiceId.toLowerCase().contains(_searchQuery) ||
          customerName.contains(_searchQuery) ||
          vehicleReg.contains(_searchQuery);
    }).toList()..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    final title = _isCollected ? 'Collected' : 'Outstanding';

    return GetBuilder<CustomerController>(
      builder: (customerCtrl) {
        return GetBuilder<VehicleController>(
          builder: (vehicleCtrl) {
            return GetBuilder<PaymentController>(
              builder: (paymentCtrl) {
                return GetBuilder<InvoiceController>(
                  builder: (invoiceCtrl) {
                    final invoices = _filteredInvoices(
                      invoiceCtrl,
                      paymentCtrl,
                      customerCtrl,
                      vehicleCtrl,
                    );
                    final totalAmount = invoices.fold<double>(
                      0.0,
                      (sum, inv) => sum + _relevantAmount(inv, paymentCtrl),
                    );

                    if (isDesktop) {
                      return Scaffold(
                        backgroundColor: Colors.white,
                        body: Column(
                          children: [
                            const AppTitleBar(),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.arrow_back),
                                          onPressed: () => Get.back(),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          title,
                                          style: const TextStyle(
                                            fontSize: 28,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const Spacer(),
                                        _summaryBadge(
                                          invoices.length,
                                          totalAmount,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 20),
                                    _buildSearchField(isDesktop: true),
                                    const SizedBox(height: 20),
                                    Expanded(
                                      child: _buildDesktopTable(
                                        invoices,
                                        invoiceCtrl,
                                        paymentCtrl,
                                        customerCtrl,
                                        vehicleCtrl,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return Scaffold(
                      backgroundColor: Colors.white,
                      appBar: AppBar(
                        backgroundColor: Colors.white,
                        elevation: 0,
                        leading: IconButton(
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.black,
                          ),
                          onPressed: () => Get.back(),
                        ),
                        title: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      body: SafeArea(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                12,
                                16,
                                12,
                              ),
                              child: _buildSearchField(isDesktop: false),
                            ),
                            Expanded(
                              child: invoices.isEmpty
                                  ? Center(
                                      child: Text(
                                        _isCollected
                                            ? 'No collected invoices found'
                                            : 'No outstanding invoices found',
                                      ),
                                    )
                                  : ListView.builder(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        0,
                                        16,
                                        16,
                                      ),
                                      itemCount: invoices.length,
                                      itemBuilder: (context, index) {
                                        return _buildMobileTile(
                                          invoices[index],
                                          invoiceCtrl,
                                          paymentCtrl,
                                          customerCtrl,
                                          vehicleCtrl,
                                        );
                                      },
                                    ),
                            ),
                            _buildMobileBottomSummary(
                              invoices.length,
                              totalAmount,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _summaryBadge(int count, double totalAmount) {
    final color = _isCollected ? Colors.black : Colors.red.shade700;
    final bgColor = _isCollected
        ? Colors.grey.shade100
        : Colors.red.shade50;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _isCollected ? Colors.grey.shade300 : Colors.red.shade200,
        ),
      ),
      child: Text(
        '$count  •  ₹${totalAmount.toStringAsFixed(2)}',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildMobileBottomSummary(int count, double totalAmount) {
    final amountColor = _isCollected ? Colors.black : Colors.red.shade700;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$count ${count == 1 ? 'Invoice' : 'Invoices'}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isCollected ? 'Total Collected' : 'Total Outstanding',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 2),
              Text(
                '₹${totalAmount.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: amountColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField({required bool isDesktop}) {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() => _searchQuery = value.trim().toLowerCase());
      },
      decoration: InputDecoration(
        hintText: 'Search by Invoice ID, Customer, Vehicle...',
        prefixIcon: const Icon(Icons.search),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(isDesktop ? 8 : 12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(isDesktop ? 8 : 12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }

  Widget _buildDesktopTable(
    List<Invoice> invoices,
    InvoiceController invoiceCtrl,
    PaymentController paymentCtrl,
    CustomerController customerCtrl,
    VehicleController vehicleCtrl,
  ) {
    if (invoices.isEmpty) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            _isCollected
                ? 'No collected invoices found'
                : 'No outstanding invoices found',
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: DataTable(
                  showCheckboxColumn: false,
                  columnSpacing: 24,
                  columns: [
                    const DataColumn(label: Text('ID')),
                    const DataColumn(label: Text('Date')),
                    const DataColumn(label: Text('Customer')),
                    const DataColumn(label: Text('Vehicle')),
                    const DataColumn(label: Text('Status')),
                    DataColumn(
                      label: Text(_isCollected ? 'Collected' : 'Outstanding'),
                    ),
                    const DataColumn(label: Text('Net Total')),
                    const DataColumn(label: Text('Actions')),
                  ],
                  rows: invoices.map((inv) {
                    final customer =
                        customerCtrl.getCustomerById(inv.customerId)?.name ??
                        'Unknown';
                    final vehicle =
                        vehicleCtrl
                            .getVehicleById(inv.vehicleId)
                            ?.registrationNumber ??
                        'Unknown';
                    final relevant = _relevantAmount(inv, paymentCtrl);
                    final netTotal = inv.grandTotal - inv.discount;

                    return DataRow(
                      onSelectChanged: (selected) {
                        if (selected == true) {
                          Get.to(
                            () =>
                                InvoicePreviewScreen(invoiceId: inv.invoiceId),
                          );
                        }
                      },
                      cells: [
                        DataCell(
                          Text(
                            inv.invoiceId,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text(_formatDate(inv.dateTime))),
                        DataCell(Text(customer)),
                        DataCell(Text(vehicle)),
                        DataCell(_statusBadge(inv.paymentStatus)),
                        DataCell(
                          Text(
                            '₹${relevant.toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text('₹${netTotal.toStringAsFixed(2)}')),
                        DataCell(_buildInvoicePopupMenu(inv, invoiceCtrl)),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMobileTile(
    Invoice inv,
    InvoiceController invoiceCtrl,
    PaymentController paymentCtrl,
    CustomerController customerCtrl,
    VehicleController vehicleCtrl,
  ) {
    final customer =
        customerCtrl.getCustomerById(inv.customerId)?.name ??
        'Unknown Customer';
    final vehicle =
        vehicleCtrl.getVehicleById(inv.vehicleId)?.registrationNumber ??
        'Unknown Vehicle';
    final relevant = _relevantAmount(inv, paymentCtrl);

    return ErpMobileTile(
      onTap: () {
        Get.to(() => InvoicePreviewScreen(invoiceId: inv.invoiceId));
      },
      leading: CircleAvatar(
        backgroundColor: Colors.grey.shade100,
        child: const Icon(Icons.receipt_long, color: Colors.black87),
      ),
      title: inv.invoiceId,
      subtitles: [
        customer,
        '$vehicle  •  ${_formatDate(inv.dateTime)}',
      ],
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const SizedBox(height: 5),
              Text(
                '₹${relevant.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              _statusBadge(inv.paymentStatus),
            ],
          ),
          _buildInvoicePopupMenu(inv, invoiceCtrl),
        ],
      ),
    );
  }

  Widget _buildInvoicePopupMenu(Invoice inv, InvoiceController invoiceCtrl) {
    return AppPopupMenu(
      options: [
        AppPopupMenuOption(
          icon: Icons.edit_outlined,
          label: 'Edit',
          onTap: () {
            Get.to(() => CreateInvoiceScreen(invoice: inv));
          },
        ),
        AppPopupMenuOption(
          icon: Icons.delete_outline,
          label: 'Delete',
          onTap: () {
            showDialog(
              context: context,
              builder: (_) => DeleteConfirmationDialog(
                title: 'Delete ${BillingDocumentType.typeOf(inv.invoiceId)}',
                message: 'Are you sure you want to delete ${inv.invoiceId}?',
                onDelete: () async {
                  await invoiceCtrl.deleteInvoice(inv.invoiceId);
                },
              ),
            );
          },
        ),
        if (BillingDocumentType.isInvoice(inv.invoiceId))
          AppPopupMenuOption(
            icon: Icons.share_outlined,
            label: 'Send Payment Reminder',
            onTap: () {
              WhatsappShare.invoicePaymentReminder(inv.invoiceId);
            },
          ),
      ],
    );
  }

  Widget _statusBadge(InvoicePaymentStatus status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: status.color,
        ),
      ),
    );
  }
}
