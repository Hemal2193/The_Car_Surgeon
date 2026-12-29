// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:tcs/controllers/business_profile_controller.dart';
import 'package:tcs/models/invoice_model.dart';
import 'package:tcs/models/invoice_payment_status.dart';
import 'package:tcs/routes/app_routes.dart';
import 'package:tcs/screens/invoices/create_invoice_screen.dart';
import 'package:tcs/screens/invoices/invoice_balance_list_screen.dart';
import 'package:tcs/screens/payments/mobile_payment_history_screen.dart';
import 'package:tcs/screens/reminders/mobile_reminders_screen.dart';
import 'package:tcs/screens/reminders/reminder_details_dialog.dart';
import 'package:tcs/screens/reminders/reminder_form_dialog.dart';
import 'package:tcs/screens/settings/settings_screen.dart';
import 'package:tcs/services/auth_service.dart';
import 'package:tcs/services/whatsapp_share.dart';
import 'package:tcs/utils/responsive.dart';
import 'package:tcs/widgets/app_popup_menu.dart';
import 'package:tcs/widgets/delete_confirmation_dialog.dart';
import 'package:tcs/widgets/erp_mobile_tile.dart';
import 'package:tcs/widgets/logout_confirmation_dialog.dart';
import 'package:tcs/widgets/payment_collection_dialog.dart';

import '../../controllers/customer_controller.dart';
import '../../controllers/vehicle_controller.dart';
import '../../controllers/item_controller.dart';
import '../../controllers/invoice_controller.dart';
import '../../controllers/payment_controller.dart';
import '../../controllers/reminder_controller.dart';

import '../../models/reminder_model.dart';

import '../customers/customer_detail_screen.dart';
import '../vehicles/vehicle_detail_screen.dart';
import '../invoices/invoice_preview_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _desktopScrollController = ScrollController();
  final ScrollController _recentTableScrollController = ScrollController();
  final ScrollController _recentTableVerticalController = ScrollController();
  final ScrollController _reminderPanelScrollController = ScrollController();
  List<SearchResult> _searchResults = [];
  bool _isSearching = false;

  String formatDate(DateTime dt) {
    String day = dt.day.toString().padLeft(2, '0');
    String month = dt.month.toString().padLeft(2, '0');
    // Extracts the last 2 digits of the year
    String year = (dt.year % 100).toString().padLeft(2, '0');

    return "$day-$month-$year";
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _desktopScrollController.dispose();
    _recentTableScrollController.dispose();
    _recentTableVerticalController.dispose();
    _reminderPanelScrollController.dispose();
    super.dispose();
  }

  void _performSearch(String query) {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    final q = query.trim().toLowerCase();
    final customerCtrl = Get.find<CustomerController>();
    final vehicleCtrl = Get.find<VehicleController>();
    final invoiceCtrl = Get.find<InvoiceController>();
    final results = <SearchResult>[];

    // Search customers
    for (final c in customerCtrl.customers) {
      if (c.name.toLowerCase().contains(q) ||
          c.customerId.toLowerCase().contains(q)) {
        results.add(
          SearchResult(
            type: SearchResultType.customer,
            primary: c.name,
            secondary: c.customerId,
            payload: c.customerId,
          ),
        );
      }
    }

    // Search vehicles
    for (final v in vehicleCtrl.vehicles) {
      if (v.registrationNumber.toLowerCase().contains(q) ||
          v.vehicleId.toLowerCase().contains(q) ||
          v.model.toLowerCase().contains(q) ||
          v.make.toLowerCase().contains(q)) {
        final customer = customerCtrl.getCustomerById(v.customerId);
        results.add(
          SearchResult(
            type: SearchResultType.vehicle,
            primary: v.registrationNumber,
            secondary: '${v.make} ${v.model} — ${customer?.name ?? "Unknown"}',
            payload: v.vehicleId,
          ),
        );
      }
    }

    // Search invoices
    for (final inv in invoiceCtrl.invoices) {
      if (inv.invoiceId.toLowerCase().contains(q)) {
        final customer = customerCtrl.getCustomerById(inv.customerId);
        results.add(
          SearchResult(
            type: SearchResultType.invoice,
            primary: inv.invoiceId,
            secondary: customer?.name ?? "Unknown",
            payload: inv.invoiceId,
          ),
        );
      }
    }

    setState(() {
      _searchResults = results.take(10).toList();
      _isSearching = true;
    });
  }

  void _openResult(SearchResult result) {
    _searchFocusNode.unfocus();
    _searchController.clear();
    setState(() {
      _searchResults = [];
      _isSearching = false;
    });

    switch (result.type) {
      case SearchResultType.customer:
        Get.to(() => CustomerDetailScreen(customerId: result.payload));
        break;
      case SearchResultType.vehicle:
        Get.to(() => VehicleDetailScreen(vehicleId: result.payload));
        break;
      case SearchResultType.invoice:
        Get.to(() => InvoicePreviewScreen(invoiceId: result.payload));
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Platform.isAndroid || Platform.isIOS) {
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.white, // background
          statusBarIconBrightness: Brightness.dark, // Android icons
          statusBarBrightness: Brightness.light, // iOS icons
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      );
    }
    if (Responsive.isDesktop(context)) {
      return _buildDesktopDashboard();
    }

    return _buildMobileDashboard();
  }

  Widget _buildDesktopDashboard() {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: false,
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: SingleChildScrollView(
        controller: _desktopScrollController,
        primary: false,
        padding: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Dashboard",
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 18),
            // =====================================================
            // UNIVERSAL SEARCH
            // =====================================================
            _buildSearchBar(),

            const SizedBox(height: 18),

            // =====================================================
            // KPI CARDS
            // =====================================================
            GetBuilder<CustomerController>(
              builder: (customerCtrl) {
                return GetBuilder<VehicleController>(
                  builder: (vehicleCtrl) {
                    return GetBuilder<ItemController>(
                      builder: (itemCtrl) {
                        return GetBuilder<InvoiceController>(
                          builder: (invoiceCtrl) {
                            return GetBuilder<PaymentController>(
                              builder: (paymentCtrl) {
                                final (
                                  totalCollected,
                                  totalOutstanding,
                                  invoiceTotal,
                                ) = _computeFinancialSummary(
                                  invoiceCtrl.onlyInvoices,
                                  paymentCtrl,
                                );

                                return _buildDesktopKpiSection(
                                  customerCtrl.customers.length,
                                  vehicleCtrl.vehicles.length,
                                  itemCtrl.items.length,
                                  invoiceCtrl.onlyInvoices.length,
                                  totalCollected,
                                  totalOutstanding,
                                  invoiceTotal,
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),

            const SizedBox(height: 18),

            // =====================================================
            // MIDDLE SECTION
            // =====================================================
            LayoutBuilder(
              builder: (context, constraints) {
                final recentPanelWidth = (constraints.maxWidth - 20) * 3 / 5;
                final minTableWidth = recentPanelWidth > 2
                    ? recentPanelWidth - 2
                    : 0.0;

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // =====================================================
                      // LEFT: RECENT INVOICES
                      // =====================================================
                      Expanded(
                        flex: 3,
                        child: _buildRecentInvoices(
                          minTableWidth: minTableWidth,
                        ),
                      ),

                      const SizedBox(width: 20),

                      // =====================================================
                      // RIGHT: REMINDER PANEL
                      // =====================================================
                      Expanded(flex: 2, child: _buildReminderPanel()),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileDashboard() {
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (Get.isRegistered<BusinessProfileController>())
                        GetBuilder<BusinessProfileController>(
                          builder: (businessCtrl) {
                            final profile = businessCtrl.activeProfile;
                            if (profile == null ||
                                profile.garageName.trim().isEmpty) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              profile.garageName.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            );
                          },
                        ),
                      const Text(
                        "Dashboard",
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Settings',
                      onPressed: () {
                        Get.to(() => const SettingsScreen());
                      },
                      icon: const Icon(Icons.settings_outlined),
                    ),
                    InkWell(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) => LogoutConfirmationDialog(
                            onLogout: () async {
                              await AuthService.logout();
                              AppRoutes.offAll(AppRoutes.login);
                            },
                          ),
                        );
                      },
                      child: const Icon(Icons.logout),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 12),

            _buildSearchBar(),

            const SizedBox(height: 12),

            _buildMobileKpis(),

            const SizedBox(height: 12),

            _buildMobileInvoices(),

            const SizedBox(height: 12),

            _buildMobileReminders(),

            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileKpis() => GetBuilder<InvoiceController>(
    builder: (invoiceCtrl) => GetBuilder<PaymentController>(
      builder: (paymentCtrl) {
        final (totalCollected, totalOutstanding, invoiceTotal) =
            _computeFinancialSummary(invoiceCtrl.onlyInvoices, paymentCtrl);

        return Column(
          children: [
            // Collected & Outstanding row
            Row(
              children: [
                Expanded(
                  child: _kpiCard(
                    "Collected",
                    "₹${totalCollected.toStringAsFixed(2)}",
                    Icons.payments_outlined,
                    _openCollectedInvoices,
                    isAmount: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _kpiCard(
                    "Outstanding",
                    "₹${totalOutstanding.toStringAsFixed(2)}",
                    Icons.pending_actions_outlined,
                    _openOutstandingInvoices,
                    tone: _KpiTone.softRed,
                    isAmount: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Invoice Total full-width card
            SizedBox(
              width: double.infinity,
              child: _kpiCard(
                "Invoice Total",
                "₹${invoiceTotal.toStringAsFixed(2)}",
                Icons.currency_rupee,
                () {},
                tone: _KpiTone.softGreen,
                isRevenue: true,
                isAmount: true,
              ),
            ),
            const SizedBox(height: 12),

            // Action buttons
            Row(
              children: [
                Expanded(
                  child: _buildPaymentActionCard(
                    icon: Icons.payments_outlined,
                    label: "Collect Payment",
                    onTap: () {
                      PaymentCollectionDialog.show(context: context);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildPaymentActionCard(
                    icon: Icons.history_outlined,
                    label: "Payment History",
                    onTap: () {
                      Get.to(() => const MobilePaymentHistoryScreen());
                    },
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );

  Widget _buildPaymentActionCard({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              // const Spacer(),
              // const Icon(Icons.chevron_right, color: Colors.white70, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileInvoices() {
    return GetBuilder<InvoiceController>(
      builder: (invoiceCtrl) {
        final customerCtrl = Get.find<CustomerController>();
        final vehicleCtrl = Get.find<VehicleController>();

        final recentInvoices = invoiceCtrl.onlyInvoices.toList()
          ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

        final latest5 = recentInvoices.take(3).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Recent Invoices",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            if (latest5.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text("No invoices found")),
              )
            else
              ...latest5.map((inv) {
                final customer = customerCtrl.getCustomerById(inv.customerId);

                final vehicle = vehicleCtrl.getVehicleById(inv.vehicleId);

                return ErpMobileTile(
                  onTap: () {
                    Get.to(
                      () => InvoicePreviewScreen(invoiceId: inv.invoiceId),
                    );
                  },

                  leading: CircleAvatar(
                    backgroundColor: Colors.grey.shade100,
                    child: const Icon(
                      Icons.receipt_long,
                      color: Colors.black87,
                    ),
                  ),

                  title: inv.invoiceId,

                  subtitles: [
                    customer?.name ?? "Unknown Customer",
                    vehicle?.registrationNumber ?? "Unknown Vehicle",
                  ],

                  trailing: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,

                        children: [
                          SizedBox(height: 5),
                          Text(
                            '₹${inv.balanceAmount.toStringAsFixed(0)}',

                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 5),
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

                          // Text(
                          //   formatDate(inv.dateTime),

                          //   style: TextStyle(
                          //     fontSize: 11,
                          //     color: Colors.grey.shade600,
                          //   ),
                          // ),

                          // const SizedBox(height: 8),
                        ],
                      ),
                      AppPopupMenu(
                        options: [
                          AppPopupMenuOption(
                            icon: Icons.edit_outlined,
                            label: "Edit",
                            onTap: () {
                              Get.to(() => CreateInvoiceScreen(invoice: inv));
                            },
                          ),

                          AppPopupMenuOption(
                            icon: Icons.delete_outline,
                            label: "Delete",
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (_) => DeleteConfirmationDialog(
                                  title: 'Delete Invoice',
                                  message:
                                      'Are you sure you want to delete ${inv.invoiceId}?',
                                  onDelete: () async {
                                    await Get.find<InvoiceController>()
                                        .deleteInvoice(inv.invoiceId);
                                  },
                                ),
                              );
                            },
                          ),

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
                    ],
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Widget _buildMobileReminders() {
    return GetBuilder<ReminderController>(
      builder: (reminderCtrl) {
        final allReminders = reminderCtrl.reminders.toList()
          ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Reminders',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                InkWell(
                  onTap: () {
                    Get.to(() => const MobileRemindersScreen());
                  },
                  child: const Text(
                    'View all',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => ReminderFormDialog.show(context: context),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(Icons.add, size: 16, color: Colors.white),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            if (allReminders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('No reminders')),
              )
            else
              ...allReminders.take(10).map((r) => _buildMobileReminderTile(r)),
          ],
        );
      },
    );
  }

  /// Determines the reminder's urgency based on due date.
  /// Returns (color, label) pair.
  (Color, String) _reminderUrgency(Reminder reminder) {
    if (reminder.completed) return (Colors.green, 'Done');

    final now = DateTime.now();
    final due = reminder.dueDate;

    // Overdue – due date is before today
    if (due.isBefore(now)) return (Colors.red, 'Overdue');

    // This week – based on weekday boundaries (Monday to Sunday)
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final endOfWeek = startOfWeek.add(const Duration(days: 7));
    if (!due.isBefore(startOfWeek) && due.isBefore(endOfWeek)) {
      return (Colors.orange, 'This Week');
    }

    // This month
    final startOfMonth = DateTime(now.year, now.month, 1);
    final startOfNextMonth = DateTime(now.year, now.month + 1, 1);
    if (!due.isBefore(startOfMonth) && due.isBefore(startOfNextMonth)) {
      return (Colors.blue, 'This Month');
    }

    // Beyond this month – still show as upcoming with month badge
    return (Colors.blue, 'Coming Month');
  }

  Widget _buildMobileReminderTile(Reminder reminder) {
    final vehicleCtrl = Get.find<VehicleController>();
    final customerCtrl = Get.find<CustomerController>();
    final reminderCtrl = Get.find<ReminderController>();

    final vehicle = vehicleCtrl.getVehicleById(reminder.vehicleId);
    final customer = customerCtrl.getCustomerById(reminder.customerId);

    final (Color color, String label) = _reminderUrgency(reminder);
    final isCompleted = reminder.completed;

    return ErpMobileTile(
      onTap: () => ReminderDetailsDialog.openForReminder(
        context: context,
        reminder: reminder,
      ),

      leading: CircleAvatar(
        backgroundColor: color.withOpacity(0.1),
        child: Icon(Icons.notifications_outlined, color: color),
      ),

      title: reminder.title,

      subtitles: [
        if (customer != null) customer.name,
        if (vehicle != null &&
            (vehicle.make.isNotEmpty || vehicle.model.isNotEmpty))
          '${vehicle.make} ${vehicle.model}',
        if (vehicle != null && vehicle.registrationNumber.isNotEmpty)
          vehicle.registrationNumber,
        if (reminder.notes != null && reminder.notes!.trim().isNotEmpty)
          reminder.notes!,
      ],

      trailing: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Column(
            children: [
              Text(
                '${reminder.dueDate.day.toString().padLeft(2, '0')}-'
                '${reminder.dueDate.month.toString().padLeft(2, '0')}-'
                '${reminder.dueDate.year.toString().substring(2)}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                  color: isCompleted ? Colors.grey : Colors.black,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          AppPopupMenu(
            options: [
              AppPopupMenuOption(
                icon: Icons.visibility_outlined,
                label: 'View Details',
                onTap: () {
                  ReminderDetailsDialog.show(
                    context: context,
                    reminderId: reminder.reminderId,
                  );
                },
              ),
              AppPopupMenuOption(
                icon: Icons.edit_outlined,
                label: 'Edit',
                onTap: () {
                  ReminderFormDialog.show(context: context, reminder: reminder);
                },
              ),
              if (!isCompleted)
                AppPopupMenuOption(
                  icon: Icons.check_sharp,
                  label: 'Mark as Done',
                  onTap: () {
                    reminderCtrl.toggleCompleted(reminder.reminderId);
                  },
                ),
              AppPopupMenuOption(
                icon: Icons.delete,
                label: 'Delete Reminder',
                onTap: () {
                  reminderCtrl.deleteReminder(reminder.reminderId);
                },
              ),
              AppPopupMenuOption(
                icon: Icons.share_outlined,
                label: "Share on Whatsapp",
                onTap: () {
                  WhatsappShare.reminderShare(reminder.reminderId);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================
  // SEARCH BAR
  // =====================================================
  Widget _buildSearchBar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            onTapOutside: (event) {
              _searchFocusNode.unfocus();
            },
            onChanged: _performSearch,
            decoration: InputDecoration(
              hintText: 'Search customers, vehicles, invoices...',
              prefixIcon: const Icon(Icons.search, color: Colors.black54),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        _performSearch('');
                        _searchFocusNode.unfocus();
                      },
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        if (_isSearching && _searchResults.isNotEmpty) ...[
          const SizedBox(height: 4),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: _searchResults.map((result) {
                IconData icon;
                switch (result.type) {
                  case SearchResultType.customer:
                    icon = Icons.person_outline;
                    break;
                  case SearchResultType.vehicle:
                    icon = Icons.directions_car_outlined;
                    break;
                  case SearchResultType.invoice:
                    icon = Icons.receipt_outlined;
                    break;
                }
                return InkWell(
                  onTap: () => _openResult(result),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(icon, size: 18, color: Colors.black54),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                result.primary,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                result.secondary,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            result.type.name,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  // =====================================================
  // FINANCIAL SUMMARY & KPI SECTION
  // =====================================================
  (double collected, double outstanding, double invoiceTotal)
  _computeFinancialSummary(
    List<Invoice> onlyInvoices,
    PaymentController paymentCtrl,
  ) {
    final totalCollected = onlyInvoices.fold<double>(
      0,
      (sum, inv) =>
          sum +
          inv.advanceAmount +
          paymentCtrl.getPaidAmountByInvoice(inv.invoiceId),
    );
    final totalOutstanding = onlyInvoices.fold<double>(
      0,
      (sum, inv) => sum + inv.balanceAmount,
    );
    return (
      totalCollected,
      totalOutstanding,
      totalCollected + totalOutstanding,
    );
  }

  void _openCollectedInvoices() {
    Get.to(
      () => const InvoiceBalanceListScreen(
        filter: InvoiceBalanceFilter.collected,
      ),
    );
  }

  void _openOutstandingInvoices() {
    Get.to(
      () => const InvoiceBalanceListScreen(
        filter: InvoiceBalanceFilter.outstanding,
      ),
    );
  }

  String _formatCurrency(double amount) {
    final isNegative = amount < 0;
    final fixed = amount.abs().toStringAsFixed(2);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final decPart = parts[1];

    final String formattedInt;
    if (intPart.length <= 3) {
      formattedInt = intPart;
    } else {
      final lastThree = intPart.substring(intPart.length - 3);
      final remaining = intPart.substring(0, intPart.length - 3);
      final buffer = StringBuffer();
      for (int i = 0; i < remaining.length; i++) {
        buffer.write(remaining[i]);
        final fromRight = remaining.length - 1 - i;
        if (fromRight > 0 && fromRight % 2 == 0) {
          buffer.write(',');
        }
      }
      formattedInt = '$buffer,$lastThree';
    }
    return '${isNegative ? '-' : ''}₹$formattedInt.$decPart';
  }

  Widget _buildDesktopKpiSection(
    int totalCustomers,
    int totalVehicles,
    int totalItems,
    int totalInvoices,
    double totalCollected,
    double totalOutstanding,
    double invoiceTotal,
  ) {
    // Two cards side by side, both the same height
    Widget pair(Widget first, Widget second) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      );
    }

    // Two equal-height rows stacked
    Widget half(Widget top, Widget bottom) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: top),
          const SizedBox(height: 12),
          Expanded(child: bottom),
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left half: financial summary
          Expanded(
            child: half(
              pair(
                _desktopKpiCard(
                  "Collected",
                  _formatCurrency(totalCollected),
                  Icons.payments_outlined,
                  _openCollectedInvoices,
                ),
                _desktopKpiCard(
                  "Outstanding",
                  _formatCurrency(totalOutstanding),
                  Icons.pending_actions_outlined,
                  _openOutstandingInvoices,
                  tone: _KpiTone.softRed,
                ),
              ),
              _desktopKpiCard(
                "Invoice Total",
                _formatCurrency(invoiceTotal),
                Icons.currency_rupee,
                () {},
                tone: _KpiTone.softGreen,
                isRevenue: true,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Container(width: 1, color: Colors.grey.shade200),
          const SizedBox(width: 16),
          // Right half: 2x2 count cards
          Expanded(
            child: half(
              pair(
                _desktopKpiCard(
                  "Total Customers",
                  totalCustomers.toString(),
                  Icons.people_outline,
                  () {},
                ),
                _desktopKpiCard(
                  "Total Vehicles",
                  totalVehicles.toString(),
                  Icons.directions_car_outlined,
                  () {},
                ),
              ),
              pair(
                _desktopKpiCard(
                  "Total Items",
                  totalItems.toString(),
                  Icons.inventory_2_outlined,
                  () {},
                ),
                _desktopKpiCard(
                  "Total Invoices",
                  totalInvoices.toString(),
                  Icons.receipt_outlined,
                  () {},
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _desktopKpiCard(
    String label,
    String value,
    IconData icon,
    VoidCallback onTap, {
    _KpiTone tone = _KpiTone.plain,
    bool isRevenue = false,
  }) {
    final Color valueColor;
    switch (tone) {
      case _KpiTone.softRed:
        valueColor = Colors.red.shade700;
      case _KpiTone.softGreen:
        valueColor = Colors.green.shade700;
      case _KpiTone.plain:
        valueColor = Colors.black;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 20, color: Colors.black54),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: valueColor,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (isRevenue) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    "Revenue",
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpiCard(
    String label,
    String value,
    IconData icon,
    VoidCallback onTap, {
    _KpiTone tone = _KpiTone.plain,
    bool isRevenue = false,
    bool isAmount = false,
  }) {
    final isMobile = Responsive.isMobile(context);

    final Color borderColor;
    final Color valueColor;

    switch (tone) {
      case _KpiTone.softRed:
        borderColor = Colors.grey.shade300;
        valueColor = Colors.red.shade700;
      case _KpiTone.softGreen:
        borderColor = Colors.grey.shade300;
        valueColor = Colors.green.shade700;
      case _KpiTone.plain:
        borderColor = Colors.grey.shade300;
        valueColor = Colors.black;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: EdgeInsets.all(isMobile ? 14 : 20),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: borderColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: isMobile ? 18 : 20, color: Colors.black54),

                  const Spacer(),

                  if (isRevenue)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 5 : 6,
                        vertical: isMobile ? 1 : 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        "Revenue",
                        style: TextStyle(
                          fontSize: isMobile ? 8 : 9,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),

              SizedBox(height: isMobile ? 10 : 12),

              Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isMobile
                      ? (isAmount ? 16 : 20)
                      : (isAmount ? 20 : 24),
                  fontWeight: FontWeight.bold,
                  color: valueColor,
                ),
              ),

              SizedBox(height: isMobile ? 2 : 4),

              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isMobile ? 11 : 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // RECENT INVOICES TABLE
  // =====================================================
  Widget _buildRecentInvoices({double minTableWidth = 0}) {
    return GetBuilder<InvoiceController>(
      builder: (invoiceCtrl) {
        final customerCtrl = Get.find<CustomerController>();

        final recentInvoices = invoiceCtrl.onlyInvoices.toList()
          ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
        final latest5 = recentInvoices.take(5).toList();

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.receipt_outlined,
                      size: 19,
                      color: Colors.black87,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        "Recent Invoices",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(6),
                      onTap: () {
                        PaymentCollectionDialog.show(context: context);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add, size: 13, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              "Collect Payment",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: Colors.grey.shade200),
              if (latest5.isEmpty)
                const Expanded(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text("No invoices found"),
                    ),
                  ),
                )
              else
                Expanded(
                  child: SingleChildScrollView(
                    controller: _recentTableVerticalController,
                    primary: false,
                    child: Scrollbar(
                      controller: _recentTableScrollController,
                      child: SingleChildScrollView(
                        controller: _recentTableScrollController,
                        primary: false,
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minWidth: minTableWidth),
                          child: Theme(
                            data: Theme.of(
                              context,
                            ).copyWith(dividerColor: Colors.grey.shade200),
                            child: DataTable(
                              showCheckboxColumn: false,
                              headingRowColor: WidgetStatePropertyAll(
                                Colors.grey.shade100,
                              ),
                              headingRowHeight: 40,
                              dataRowMinHeight: 44,
                              dataRowMaxHeight: 48,
                              horizontalMargin: 16,
                              columnSpacing: 28,
                              columns: const [
                                DataColumn(
                                  label: Text(
                                    "Invoice ID",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    "Customer",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    "Status",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  numeric: true,
                                  label: Text(
                                    "Balance",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    "Date",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    "Actions",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                              ],
                              rows: latest5.map((inv) {
                                final customer = customerCtrl.getCustomerById(
                                  inv.customerId,
                                );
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
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        customer?.name ?? "Unknown",
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    DataCell(
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: inv.paymentStatus.color
                                              .withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          inv.paymentStatus.label,
                                          style: TextStyle(
                                            color: inv.paymentStatus.color,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        _formatCurrency(inv.balanceAmount),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        "${inv.dateTime.day.toString().padLeft(2, '0')}-"
                                        "${inv.dateTime.month.toString().padLeft(2, '0')}-"
                                        "${(inv.dateTime.year % 100).toString().padLeft(2, '0')}",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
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
                                                      title: "Delete Invoice",
                                                      message:
                                                          "Are you sure you want to delete ${inv.invoiceId}?",
                                                      onDelete: () async {
                                                        await invoiceCtrl
                                                            .deleteInvoice(
                                                              inv.invoiceId,
                                                            );
                                                      },
                                                    ),
                                              );
                                            },
                                          ),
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
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // =====================================================
  // REMINDER PANEL
  // =====================================================
  Widget _buildReminderPanel() {
    return GetBuilder<ReminderController>(
      builder: (reminderCtrl) {
        final allReminders = reminderCtrl.reminders.toList()
          ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
        final overdueCount = reminderCtrl.getOverdueReminders().length;
        final top5 = allReminders.take(5).toList();

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.notifications_outlined,
                      size: 19,
                      color: Colors.black87,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        "Reminders",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "${allReminders.length} total",
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (overdueCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          "$overdueCount overdue",
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'New Reminder',
                      child: InkWell(
                        mouseCursor: SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => ReminderFormDialog.show(context: context),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            Icons.add,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: Colors.grey.shade200),
              if (top5.isEmpty)
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 28,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "No reminders",
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                Expanded(
                  child: SingleChildScrollView(
                    controller: _reminderPanelScrollController,
                    primary: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: top5.map(_buildDesktopReminderTile).toList(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDesktopReminderTile(Reminder r) {
    final vehicleCtrl = Get.find<VehicleController>();
    final customerCtrl = Get.find<CustomerController>();
    final reminderCtrl = Get.find<ReminderController>();
    final vehicle = vehicleCtrl.getVehicleById(r.vehicleId);
    final customer = customerCtrl.getCustomerById(r.customerId);
    final vehicleInfo = vehicle != null
        ? '${vehicle.make} ${vehicle.model} (${vehicle.registrationNumber})'
        : null;
    final customerName = customer?.name;

    final (Color dotColor, String label) = _reminderUrgency(r);
    final isCompleted = r.completed;
    final Color bgColor = isCompleted
        ? Colors.green.shade50
        : dotColor == Colors.red
        ? Colors.red.shade50
        : dotColor == Colors.orange
        ? Colors.orange.shade50
        : Colors.blue.shade50;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () => ReminderDetailsDialog.openForReminder(
          context: context,
          reminder: r,
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 5,
                    decoration: BoxDecoration(
                      color: dotColor.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.title,
                                softWrap: true,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  decoration: isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: isCompleted
                                      ? Colors.grey
                                      : Colors.black,
                                ),
                              ),
                              if (customerName != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.person_outline,
                                        size: 12,
                                        color: Colors.grey.shade900,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          customerName,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade900,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (vehicleInfo != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.directions_car_outlined,
                                        size: 12,
                                        color: Colors.grey.shade900,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          vehicleInfo,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade900,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (r.notes != null && r.notes!.isNotEmpty)
                                Text(
                                  r.notes!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade900,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              children: [
                                Text(
                                  "${r.dueDate.day.toString().padLeft(2, '0')}-"
                                  "${r.dueDate.month.toString().padLeft(2, '0')}-"
                                  "${r.dueDate.year}",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    decoration: isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: isCompleted
                                        ? Colors.grey
                                        : Colors.black,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bgColor,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 8,
                                      color: dotColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            AppPopupMenu(
                              options: [
                                AppPopupMenuOption(
                                  icon: Icons.visibility_outlined,
                                  label: "View Details",
                                  onTap: () {
                                    ReminderDetailsDialog.show(
                                      context: context,
                                      reminderId: r.reminderId,
                                    );
                                  },
                                ),
                                AppPopupMenuOption(
                                  icon: Icons.edit_outlined,
                                  label: "Edit",
                                  onTap: () {
                                    ReminderFormDialog.show(
                                      context: context,
                                      reminder: r,
                                    );
                                  },
                                ),
                                if (!isCompleted)
                                  AppPopupMenuOption(
                                    icon: Icons.check_sharp,
                                    label: "Mark as Done",
                                    onTap: () {
                                      reminderCtrl.toggleCompleted(
                                        r.reminderId,
                                      );
                                    },
                                  ),
                                AppPopupMenuOption(
                                  icon: Icons.delete_forever,
                                  label: "Delete",
                                  onTap: () {
                                    reminderCtrl.deleteReminder(r.reminderId);
                                  },
                                ),
                                AppPopupMenuOption(
                                  icon: Icons.share_outlined,
                                  label: "Share on Whatsapp",
                                  onTap: () {
                                    WhatsappShare.reminderShare(r.reminderId);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// SEARCH RESULT MODEL
// =====================================================
enum SearchResultType { customer, vehicle, invoice }

enum _KpiTone { plain, softRed, softGreen }

class SearchResult {
  final SearchResultType type;
  final String primary;
  final String secondary;
  final String payload;

  SearchResult({
    required this.type,
    required this.primary,
    required this.secondary,
    required this.payload,
  });
}
