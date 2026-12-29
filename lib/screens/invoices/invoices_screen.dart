import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:tcs/models/invoice_model.dart';
import 'package:tcs/models/invoice_payment_status.dart';
import 'package:tcs/screens/invoices/create_invoice_screen.dart';
import 'package:tcs/screens/invoices/invoice_preview_screen.dart';
import 'package:tcs/services/whatsapp_share.dart';
import 'package:tcs/utils/billing_document_type.dart';
import 'package:tcs/utils/responsive.dart';
import 'package:tcs/widgets/erp_mobile_tile.dart';

import '../../controllers/invoice_controller.dart';
import '../../controllers/customer_controller.dart';
import '../../controllers/vehicle_controller.dart';
import '../../widgets/adder_button.dart';
import '../../widgets/app_popup_menu.dart';
import '../../widgets/delete_confirmation_dialog.dart';

/// Tab selection for billing screen
enum _BillingTab { invoices, quotations }

class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  _BillingTab _selectedTab = _BillingTab.invoices;
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Get.find<InvoiceController>().isQuotationTabSelected.value = false;
      }
    });
    _tabController = TabController(length: 2, vsync: this);
    _tabController!.addListener(_handleTabChanged);
    _tabController!.animation?.addListener(_handleTabSwipe);
  }

  void _handleTabChanged() {
    final controller = _tabController;
    if (controller == null) return;
    _updateTabSelection(controller.index);
  }

  void _handleTabSwipe() {
    final animation = _tabController?.animation;
    if (animation == null) return;
    _updateTabSelection(animation.value.round());
  }

  void _updateTabSelection(int index) {
    final nextTab = index == 1 ? _BillingTab.quotations : _BillingTab.invoices;
    final isQuotation = nextTab == _BillingTab.quotations;

    final invoiceCtrl = Get.find<InvoiceController>();
    if (invoiceCtrl.isQuotationTabSelected.value != isQuotation) {
      invoiceCtrl.isQuotationTabSelected.value = isQuotation;
    }
    if (_selectedTab != nextTab && mounted) {
      setState(() {
        _selectedTab = nextTab;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController?.animation?.removeListener(_handleTabSwipe);
    _tabController?.removeListener(_handleTabChanged);
    _tabController?.dispose();
    super.dispose();
  }

  String formatDate(DateTime dt) {
    String day = dt.day.toString().padLeft(2, '0');
    String month = dt.month.toString().padLeft(2, '0');
    String year = (dt.year % 100).toString().padLeft(2, '0');
    return "$day-$month-$year";
  }

  bool matchesSearch(Invoice inv, CustomerController cc) {
    if (_searchQuery.isEmpty) return true;
    final q = _searchQuery.toLowerCase();
    final customerName =
        cc.getCustomerById(inv.customerId)?.name.toLowerCase() ?? "";
    return inv.invoiceId.toLowerCase().contains(q) ||
        customerName.contains(q) ||
        inv.dateTime.toString().toLowerCase().contains(q);
  }

  List<Invoice> _filteredInvoices(InvoiceController invoiceController) {
    switch (_selectedTab) {
      case _BillingTab.invoices:
        return invoiceController.onlyInvoices;
      case _BillingTab.quotations:
        return invoiceController.onlyQuotations;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Platform.isAndroid || Platform.isIOS) {
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.white,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
      );
    }
    if (Responsive.isDesktop(context)) {
      return _buildDesktopBilling();
    }
    return _buildMobileBilling();
  }

  // ================================================================
  // DESKTOP – Toggleable tab bar at top, then same table structure
  // ================================================================

  Widget _buildDesktopBilling() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                "Billing",
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              // Tab toggle
              Container(
                margin: const EdgeInsets.only(right: 16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    _tabButton('Invoices', _BillingTab.invoices),
                    Container(
                      width: 1,
                      height: 30,
                      color: Colors.grey.shade300,
                    ),
                    _tabButton('Quotations', _BillingTab.quotations),
                  ],
                ),
              ),
              adderButton(
                label: _selectedTab == _BillingTab.invoices
                    ? "Create Invoice"
                    : "Create Quotation",
                onPressed: () {
                  Get.to(
                    () => CreateInvoiceScreen(
                      isQuotation: _selectedTab == _BillingTab.quotations,
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() => _searchQuery = value.trim().toLowerCase());
            },
            decoration: InputDecoration(
              hintText: 'Search invoices...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: GetBuilder<CustomerController>(
              builder: (customerController) {
                return GetBuilder<VehicleController>(
                  builder: (vehicleController) {
                    return GetBuilder<InvoiceController>(
                      builder: (invoiceController) {
                        final docs = _filteredInvoices(invoiceController)
                            .where(
                              (inv) => matchesSearch(inv, customerController),
                            )
                            .toList();

                        if (docs.isEmpty) {
                          return Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                _selectedTab == _BillingTab.invoices
                                    ? "No invoices found"
                                    : "No quotations found",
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
                          child: SingleChildScrollView(
                            child: DataTable(
                              showCheckboxColumn: false,
                              columnSpacing: 40,
                              columns: const [
                                DataColumn(label: Text("ID")),
                                DataColumn(label: Text("Date")),
                                DataColumn(label: Text("Customer")),
                                DataColumn(label: Text("Vehicle")),
                                DataColumn(label: Text("Items")),
                                DataColumn(label: Text("Amount")),
                                DataColumn(label: Text("Actions")),
                              ],
                              rows: docs.map((inv) {
                                final customer = customerController
                                    .getCustomerById(inv.customerId);
                                final vehicle = vehicleController
                                    .getVehicleById(inv.vehicleId);
                                final customerName =
                                    customer?.name ?? "Unknown";
                                final vehicleReg =
                                    vehicle?.registrationNumber ?? "Unknown";
                                final itemsCount = inv.items.length;

                                return DataRow(
                                  onSelectChanged: (selected) {
                                    if (selected == true) {
                                      Get.to(
                                        () => InvoicePreviewScreen(
                                          invoiceId: inv.invoiceId,
                                        ),
                                      );
                                    }
                                  },
                                  cells: [
                                    DataCell(
                                      Text(
                                        inv.invoiceId,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    DataCell(Text(formatDate(inv.dateTime))),
                                    DataCell(Text(customerName)),
                                    DataCell(Text(vehicleReg)),
                                    DataCell(Text(itemsCount.toString())),
                                    DataCell(
                                      Text(inv.grandTotal.toStringAsFixed(2)),
                                    ),
                                    DataCell(
                                      AppPopupMenu(
                                        options: [
                                          AppPopupMenuOption(
                                            icon: Icons.edit_outlined,
                                            label: 'Edit',
                                            onTap: () {
                                              Get.to(
                                                () => CreateInvoiceScreen(
                                                  invoice: inv,
                                                ),
                                              );
                                            },
                                          ),
                                          AppPopupMenuOption(
                                            icon: Icons.delete_outline,
                                            label: 'Delete',
                                            onTap: () {
                                              showDialog(
                                                context: context,
                                                builder: (_) =>
                                                    DeleteConfirmationDialog(
                                                      title:
                                                          "Delete ${BillingDocumentType.typeOf(inv.invoiceId)}",
                                                      message:
                                                          "Are you sure you want to delete ${inv.invoiceId}?",
                                                      onDelete: () async {
                                                        await invoiceController
                                                            .deleteInvoice(
                                                              inv.invoiceId,
                                                            );
                                                      },
                                                    ),
                                              );
                                            },
                                          ),
                                          if (BillingDocumentType.isInvoice(
                                            inv.invoiceId,
                                          ))
                                            AppPopupMenuOption(
                                              icon: Icons.share_outlined,
                                              label: "Send Payment Reminder",
                                              onTap: () {
                                                WhatsappShare.invoicePaymentReminder(
                                                  inv.invoiceId,
                                                );
                                              },
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabButton(String label, _BillingTab tab) {
    final isSelected = _selectedTab == tab;
    return GestureDetector(
      onTap: () {
        _tabController?.animateTo(tab == _BillingTab.invoices ? 0 : 1);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.black : Colors.transparent,
          borderRadius: tab == _BillingTab.invoices
              ? const BorderRadius.only(
                  topLeft: Radius.circular(7),
                  bottomLeft: Radius.circular(7),
                )
              : const BorderRadius.only(
                  topRight: Radius.circular(7),
                  bottomRight: Radius.circular(7),
                ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.black87,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  // ================================================================
  // MOBILE
  // ================================================================

  Widget _buildMobileBilling() {
    return SafeArea(
      bottom: false,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            children: [
              _buildMobileHeader(),
              const SizedBox(height: 12),
              SizedBox(
                height: 38,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicator: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.black54,
                    labelStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    tabs: const [
                      Tab(text: 'Invoices'),
                      Tab(text: 'Quotations'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildSearch(),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildMobileBillingList(_BillingTab.invoices),
                    _buildMobileBillingList(_BillingTab.quotations),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileHeader() {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Billing',
        style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() => _searchQuery = value.trim().toLowerCase());
      },
      decoration: InputDecoration(
        hintText: 'Search...',
        prefixIcon: const Icon(Icons.search),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }

  Widget _buildMobileBillingList(_BillingTab tab) {
    return GetBuilder<CustomerController>(
      builder: (customerController) {
        return GetBuilder<VehicleController>(
          builder: (vehicleController) {
            return GetBuilder<InvoiceController>(
              builder: (invoiceController) {
                final docs =
                    (tab == _BillingTab.invoices
                            ? invoiceController.onlyInvoices
                            : invoiceController.onlyQuotations)
                        .where((inv) => matchesSearch(inv, customerController))
                        .toList();

                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      tab == _BillingTab.invoices
                          ? "No invoices found"
                          : "No quotations found",
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 150),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    return _buildDocTile(docs[docs.length - index - 1]);
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildDocTile(Invoice inv) {
    final customerController = Get.find<CustomerController>();
    final vehicleController = Get.find<VehicleController>();
    final customer = customerController.getCustomerById(inv.customerId);
    final vehicle = vehicleController.getVehicleById(inv.vehicleId);
    final tax = inv.items.fold<double>(
      0.0,
      (sum, item) => sum + item.taxAmount,
    );
    final isInvoice = BillingDocumentType.isInvoice(inv.invoiceId);

    return ErpMobileTile(
      onTap: () {
        Get.to(() => InvoicePreviewScreen(invoiceId: inv.invoiceId));
      },
      leading: CircleAvatar(
        backgroundColor: Colors.grey.shade100,
        child: Icon(
          isInvoice ? Icons.receipt_long : Icons.description_outlined,
          color: Colors.black87,
        ),
      ),
      title: inv.invoiceId,
      subtitles: [
        customer?.name ?? 'Unknown Customer',
        vehicle?.registrationNumber ?? 'Unknown Vehicle',
        '${inv.items.length} items • Tax ₹${tax.toStringAsFixed(0)}',
      ],
      trailing: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 5),
              Text(
                '₹${inv.grandTotal.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              if (isInvoice)
                Container(
                  width: 50,
                  decoration: BoxDecoration(
                    color: inv.paymentStatus.color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Center(
                      child: Text(
                        inv.paymentStatus.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: inv.paymentStatus.color,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          AppPopupMenu(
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
                      title:
                          'Delete ${BillingDocumentType.typeOf(inv.invoiceId)}',
                      message:
                          'Are you sure you want to delete ${inv.invoiceId}?',
                      onDelete: () async {
                        await Get.find<InvoiceController>().deleteInvoice(
                          inv.invoiceId,
                        );
                      },
                    ),
                  );
                },
              ),
              if (isInvoice)
                AppPopupMenuOption(
                  icon: Icons.share_outlined,
                  label: "Send Payment Reminder",
                  onTap: () {
                    WhatsappShare.invoicePaymentReminder(inv.invoiceId);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
