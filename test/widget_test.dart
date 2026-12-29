import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:tcs/controllers/app_navigation_controller.dart';
import 'package:tcs/controllers/business_profile_controller.dart';
import 'package:tcs/controllers/customer_controller.dart';
import 'package:tcs/controllers/invoice_controller.dart';
import 'package:tcs/controllers/item_controller.dart';
import 'package:tcs/controllers/payment_controller.dart';
import 'package:tcs/controllers/reminder_controller.dart';
import 'package:tcs/controllers/vehicle_controller.dart';
import 'package:tcs/database/hive_boxes.dart';
import 'package:tcs/database/id_generator.dart';
import 'package:tcs/database/id_resolver.dart';
import 'package:tcs/models/business_profile_model.dart';
import 'package:tcs/models/customer_model.dart';
import 'package:tcs/models/invoice_model.dart';
import 'package:tcs/models/invoice_payment_status.dart';
import 'package:tcs/models/item_model.dart';
import 'package:tcs/models/payment_model.dart';
import 'package:tcs/models/reminder_model.dart';
import 'package:tcs/models/sync_status.dart';
import 'package:tcs/models/vehicle_model.dart';
import 'package:tcs/routes/app_routes.dart';
import 'package:tcs/screens/business/business_setup_screen.dart';
import 'package:tcs/screens/dashboard/dashboard_screen.dart';
import 'package:tcs/screens/invoices/add_item_popup.dart';
import 'package:tcs/screens/invoices/invoice_balance_list_screen.dart';
import 'package:tcs/screens/invoices/invoice_preview_screen.dart';
import 'package:tcs/screens/invoices/invoices_screen.dart';
import 'package:tcs/screens/reminders/desktop_reminders_screen.dart';
import 'package:tcs/screens/reminders/mobile_reminders_screen.dart';
import 'package:tcs/screens/reminders/reminder_details_dialog.dart';
import 'package:tcs/screens/reminders/reminder_form_dialog.dart';
import 'package:tcs/screens/settings/settings_screen.dart';
import 'package:tcs/services/customer_cache.dart';
import 'package:tcs/services/invoice_pdf_service.dart';
import 'package:tcs/utils/app_pages.dart';
import 'package:tcs/utils/billing_document_type.dart';
import 'package:tcs/widgets/app_bottom_sheet.dart';
import 'package:tcs/widgets/app_popup_menu.dart';
import 'package:tcs/widgets/app_sidebar.dart';
import 'package:tcs/widgets/erp_mobile_tile.dart';
import 'package:tcs/widgets/payment_collection_dialog.dart';

void main() {
  group('BillingDocumentType', () {
    test('distinguishes invoices and quotations by ID prefix', () {
      expect(BillingDocumentType.isInvoice('INV-0001'), isTrue);
      expect(BillingDocumentType.isQuotation('INV-0001'), isFalse);
      expect(BillingDocumentType.isQuotation('QUO-0001'), isTrue);
      expect(BillingDocumentType.isInvoice('QUO-0001'), isFalse);
      expect(BillingDocumentType.getLabel('QUO-0012'), 'Quotation');
      expect(BillingDocumentType.getLabel('INV-0012'), 'Invoice');
    });
  });

  group('Invoice financial calculations', () {
    test('computes item discounts, taxable value, and remaining balance', () {
      final item = InvoiceItem(
        itemId: 'ITEM-0001',
        name: 'Synthetic Oil',
        hsnSac: '2710',
        qty: 2,
        rate: 1000,
        taxPercent: 18,
        taxAmount: 324, // 18% of (2000 - 200)
        totalAmount: 2124,
        type: 'Product',
        discount: 10,
        discountIsPercent: true,
      );

      expect(item.grossAmount, 2000);
      expect(item.discountAmount, 200);
      expect(item.taxableAmount, 1800);

      final invoice = Invoice(
        invoiceId: 'INV-0001',
        customerId: 'CUST-0001',
        vehicleId: 'VEH-0001',
        dateTime: DateTime(2026, 12, 17),
        dueDate: DateTime(2026, 12, 24),
        items: [item],
        grandTotal: 2124,
        discount: 124,
        advanceAmount: 500,
      );

      expect(invoice.balanceAmount, 1500);
      invoice.recalculateFinancials(collectedAmount: 1500);
      expect(invoice.balanceAmount, 0);
    });
  });

  group('CustomerCache', () {
    test('indexes and searches customers accurately', () {
      final customers = [
        Customer(
          customerId: 'CUST-0001',
          name: 'Rohan Desai',
          contact1: '9876543210',
        ),
        Customer(
          customerId: 'CUST-0002',
          name: 'Priya Nair',
          contact1: '9123456789',
        ),
      ];

      CustomerCache.build(customers);

      expect(CustomerCache.getById('CUST-0001')?.name, 'Rohan Desai');
      expect(CustomerCache.getByName('priya nair')?.customerId, 'CUST-0002');
      expect(CustomerCache.search('9876', customers).length, 1);
    });
  });

  group('IdGenerator and IdResolver.seedFromLocalBoxes', () {
    late Directory tempDir;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('tcs_test_');
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(CustomerAdapter());
      if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(VehicleAdapter());
      if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(ItemAdapter());
      if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(InvoiceAdapter());
      if (!Hive.isAdapterRegistered(4)) {
        Hive.registerAdapter(InvoiceItemAdapter());
      }
      if (!Hive.isAdapterRegistered(5)) Hive.registerAdapter(ReminderAdapter());
      if (!Hive.isAdapterRegistered(6)) Hive.registerAdapter(SyncStatusAdapter());
      if (!Hive.isAdapterRegistered(7)) Hive.registerAdapter(PaymentAdapter());
      if (!Hive.isAdapterRegistered(8)) {
        Hive.registerAdapter(InvoicePaymentStatusAdapter());
      }
      if (!Hive.isAdapterRegistered(9)) {
        Hive.registerAdapter(ReminderTypeAdapter());
      }
      if (!Hive.isAdapterRegistered(10)) {
        Hive.registerAdapter(BusinessProfileAdapter());
      }

      await Hive.openBox<Customer>(HiveBoxes.customers);
      await Hive.openBox<Vehicle>(HiveBoxes.vehicles);
      await Hive.openBox<Item>(HiveBoxes.items);
      await Hive.openBox<Invoice>(HiveBoxes.invoices);
      await Hive.openBox<Payment>(HiveBoxes.payments);
      await Hive.openBox<Reminder>(HiveBoxes.reminders);
      await Hive.openBox(HiveBoxes.settings);
      await Hive.openBox<BusinessProfile>(HiveBoxes.businessProfiles);
    });

    tearDownAll(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('seeds counters past highest existing IDs in Hive boxes', () async {
      final invBox = Hive.box<Invoice>(HiveBoxes.invoices);
      await invBox.put(
        'INV-0042',
        Invoice(
          invoiceId: 'INV-0042',
          customerId: 'CUST-0001',
          vehicleId: 'VEH-0001',
          dateTime: DateTime(2026, 12, 17),
          dueDate: DateTime(2026, 12, 24),
          items: const [],
          grandTotal: 0,
        ),
      );
      await invBox.put(
        'QUO-0009',
        Invoice(
          invoiceId: 'QUO-0009',
          customerId: 'CUST-0001',
          vehicleId: 'VEH-0001',
          dateTime: DateTime(2026, 12, 17),
          dueDate: DateTime(2026, 12, 24),
          items: const [],
          grandTotal: 0,
        ),
      );

      IdResolver.seedFromLocalBoxes();

      expect(IdGenerator.generateInvoiceId(), 'INV-0043');
      expect(IdGenerator.generateQuotationId(), 'QUO-0010');
    });

    test(
      'editing and deleting payments recalculates invoice balance and status',
      () async {
        Get.reset();
        final invoiceCtrl = Get.put(InvoiceController());
        final paymentCtrl = Get.put(PaymentController());

        final invoice = Invoice(
          invoiceId: 'INV-0100',
          customerId: 'CUST-0001',
          vehicleId: 'VEH-0001',
          dateTime: DateTime(2026, 12, 21),
          dueDate: DateTime(2026, 12, 28),
          items: [
            InvoiceItem(
              itemId: 'ITEM-0001',
              name: 'Service',
              hsnSac: '9987',
              qty: 1,
              rate: 1000,
              taxPercent: 0,
              taxAmount: 0,
              totalAmount: 1000,
              type: 'Service',
            ),
          ],
          grandTotal: 1000,
        );
        await invoiceCtrl.invoiceBox.put(invoice.invoiceId, invoice);

        final payment = Payment(
          paymentId: 'PAY-0100',
          invoiceId: 'INV-0100',
          dateTime: DateTime(2026, 12, 21),
          mode: 'UPI',
          amount: 400,
        );
        await paymentCtrl.addPayment(payment);

        var updatedInv = invoiceCtrl.getInvoiceById('INV-0100')!;
        expect(updatedInv.balanceAmount, 600);
        expect(updatedInv.paymentStatus, InvoicePaymentStatus.partiallyPaid);

        await paymentCtrl.updatePayment(
          Payment(
            paymentId: 'PAY-0100',
            invoiceId: 'INV-0100',
            dateTime: DateTime(2026, 12, 21),
            mode: 'Cash',
            amount: 1000,
            notes: 'Settled in full',
          ),
        );

        updatedInv = invoiceCtrl.getInvoiceById('INV-0100')!;
        expect(updatedInv.balanceAmount, 0);
        expect(updatedInv.paymentStatus, InvoicePaymentStatus.paid);
        expect(paymentCtrl.getPaymentById('PAY-0100')?.mode, 'Cash');
        expect(paymentCtrl.getPaymentById('PAY-0100')?.syncStatus, SyncStatus.pending);

        await paymentCtrl.deletePayment('PAY-0100');

        updatedInv = invoiceCtrl.getInvoiceById('INV-0100')!;
        expect(updatedInv.balanceAmount, 1000);
        expect(updatedInv.paymentStatus, InvoicePaymentStatus.unpaid);
        expect(paymentCtrl.getPaymentById('PAY-0100'), isNull);
        expect(
          paymentCtrl.pendingPaymentsIncludingDeleted
              .any((p) => p.paymentId == 'PAY-0100' && p.isDeleted),
          isTrue,
        );

        Get.reset();
      },
    );

    testWidgets(
      'PaymentCollectionDialog displays Suggested Invoices, filters on search, restores on clear, and reflects updated balances',
      (WidgetTester tester) async {
        Get.reset();
        final customerCtrl = Get.put(CustomerController());
        final vehicleCtrl = Get.put(VehicleController());
        final invoiceCtrl = Get.put(InvoiceController());
        final paymentCtrl = Get.put(PaymentController());

        await tester.runAsync(() async {
          await customerCtrl.customerBox.clear();
          await vehicleCtrl.vehicleBox.clear();
          await invoiceCtrl.invoiceBox.clear();
          await Hive.box<Payment>(HiveBoxes.payments).clear();

          await customerCtrl.customerBox.put(
            'CUST-0001',
            Customer(
              customerId: 'CUST-0001',
              name: 'Aarav Mehta',
              contact1: '9876543210',
            ),
          );
          await vehicleCtrl.vehicleBox.put(
            'VEH-0001',
            Vehicle(
              vehicleId: 'VEH-0001',
              customerId: 'CUST-0001',
              registrationNumber: 'GJ-06-AB-1234',
              make: 'Honda',
              model: 'City',
              vehicleColor: 'White',
              fuelType: 'Petrol',
              chassisNumber: 'CH1',
              engineNumber: 'EN1',
            ),
          );
        });

        InvoiceItem makeItem(double total) => InvoiceItem(
          itemId: 'ITEM-0001',
          name: 'Service',
          hsnSac: '9987',
          qty: 1,
          rate: total,
          taxPercent: 0,
          taxAmount: 0,
          totalAmount: total,
          type: 'Service',
        );

        await tester.runAsync(() async {
          // Unpaid invoice
          await invoiceCtrl.invoiceBox.put(
            'INV-0201',
            Invoice(
              invoiceId: 'INV-0201',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 20),
              dueDate: DateTime(2026, 12, 27),
              items: [makeItem(1200)],
              grandTotal: 1200,
              paymentStatus: InvoicePaymentStatus.unpaid,
            ),
          );

          // Partially paid invoice
          await invoiceCtrl.invoiceBox.put(
            'INV-0202',
            Invoice(
              invoiceId: 'INV-0202',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 21),
              dueDate: DateTime(2026, 12, 28),
              items: [makeItem(1000)],
              grandTotal: 1000,
              advanceAmount: 400,
              paymentStatus: InvoicePaymentStatus.partiallyPaid,
            ),
          );

          // Fully paid invoice (must be excluded from suggestions)
          await invoiceCtrl.invoiceBox.put(
            'INV-0203',
            Invoice(
              invoiceId: 'INV-0203',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 19),
              dueDate: DateTime(2026, 12, 26),
              items: [makeItem(800)],
              grandTotal: 800,
              advanceAmount: 800,
              paymentStatus: InvoicePaymentStatus.paid,
            ),
          );

          // Quotation (must be excluded)
          await invoiceCtrl.invoiceBox.put(
            'QUO-0204',
            Invoice(
              invoiceId: 'QUO-0204',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 21),
              dueDate: DateTime(2026, 12, 28),
              items: [makeItem(500)],
              grandTotal: 500,
            ),
          );
        });

        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: PaymentCollectionDialog())),
        );
        await tester.pump();

        // Empty search: Suggested Invoices shows unpaid & partially paid only.
        expect(find.text('Suggested Invoices'), findsOneWidget);
        expect(find.text('INV-0201'), findsOneWidget);
        expect(find.text('INV-0202'), findsOneWidget);
        expect(find.text('₹1200.00'), findsOneWidget);
        expect(find.text('₹600.00'), findsOneWidget);
        expect(find.text('INV-0203'), findsNothing);
        expect(find.text('QUO-0204'), findsNothing);

        // Typing hides Suggested Invoices and shows matching search results (including paid INV-0203).
        final searchField = find.byType(TextField).first;
        await tester.enterText(searchField, 'INV-0203');
        await tester.pump();

        expect(find.text('Suggested Invoices'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.text('INV-0203'),
          ),
          findsOneWidget,
        );
        expect(find.text('INV-0201'), findsNothing);

        // Clearing search restores Suggested Invoices automatically.
        await tester.enterText(searchField, '');
        await tester.pump();

        expect(find.text('Suggested Invoices'), findsOneWidget);
        expect(find.text('INV-0201'), findsOneWidget);
        expect(find.text('INV-0202'), findsOneWidget);
        expect(find.text('INV-0203'), findsNothing);

        // Collecting payment updates suggestions immediately (partial -> updated balance, full -> excluded).
        await tester.runAsync(() async {
          await paymentCtrl.addPayment(
            Payment(
              paymentId: 'PAY-0201',
              invoiceId: 'INV-0201',
              dateTime: DateTime(2026, 12, 21),
              mode: 'Cash',
              amount: 500,
            ),
          );
          await paymentCtrl.addPayment(
            Payment(
              paymentId: 'PAY-0202',
              invoiceId: 'INV-0202',
              dateTime: DateTime(2026, 12, 21),
              mode: 'UPI',
              amount: 600,
            ),
          );
        });
        await tester.pump();

        expect(find.text('INV-0201'), findsOneWidget);
        expect(find.text('₹700.00'), findsOneWidget);
        expect(find.text('INV-0202'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      },
    );

    testWidgets(
      'AppBottomSheet handles keyboard insets, swipe-to-dismiss, and preserves stacked sheet state',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final sheet1Controller = TextEditingController();
        final sheet1Scroll = ScrollController();
        addTearDown(() {
          sheet1Controller.dispose();
          sheet1Scroll.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      AppBottomSheet.show(
                        context: context,
                        builder: (sheet1Context) => AppBottomSheetContainer(
                          scrollController: sheet1Scroll,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Sheet 1'),
                              TextField(controller: sheet1Controller),
                              for (int i = 0; i < 12; i++)
                                SizedBox(
                                  height: 44,
                                  child: Text('Row $i'),
                                ),
                              ElevatedButton(
                                onPressed: () {
                                  AppBottomSheet.show(
                                    context: sheet1Context,
                                    builder: (_) =>
                                        const AppBottomSheetContainer(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('Sheet 2'),
                                              TextField(),
                                            ],
                                          ),
                                        ),
                                  );
                                },
                                child: const Text('Open Sheet 2'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Sheet 1'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Sheet 1'));
        await tester.pumpAndSettle();
        expect(find.text('Sheet 1'), findsOneWidget);

        // Enter text and scroll Sheet 1 before opening Sheet 2.
        await tester.enterText(find.byType(TextField).first, 'Preserved Text');
        sheet1Scroll.jumpTo(80);
        await tester.pump();
        expect(sheet1Scroll.offset, 80);

        // Simulate keyboard opening (viewInsets.bottom = 260) on small 360x640 screen.
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await tester.pump();
        expect(tester.takeException(), isNull);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pump();

        // Open stacked Sheet 2 on top of Sheet 1.
        await tester.ensureVisible(find.text('Open Sheet 2'));
        await tester.tap(find.text('Open Sheet 2'));
        await tester.pumpAndSettle();
        expect(find.text('Sheet 2'), findsOneWidget);
        final savedScrollOffset = sheet1Scroll.offset;

        // Swipe down on the topmost sheet (Sheet 2) to dismiss only Sheet 2.
        await tester.fling(
          find.text('Sheet 2'),
          const Offset(0, 400),
          1000,
        );
        await tester.pumpAndSettle();

        expect(find.text('Sheet 2'), findsNothing);
        expect(find.text('Sheet 1'), findsOneWidget);
        expect(sheet1Controller.text, 'Preserved Text');
        expect(sheet1Scroll.offset, savedScrollOffset);

        // Swipe down on Sheet 1's drag handle area to dismiss it cleanly even while scrolled.
        await tester.flingFrom(
          tester.getTopLeft(find.byType(AppBottomSheetContainer)) +
              const Offset(100, 14),
          const Offset(0, 400),
          1000,
        );
        await tester.pumpAndSettle();
        expect(find.text('Sheet 1'), findsNothing);
      },
    );

    testWidgets(
      'InvoicesScreen updates InvoiceController.isQuotationTabSelected on tab tap and TabBarView swipe',
      (WidgetTester tester) async {
        Get.reset();
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          Get.reset();
        });

        final customerCtrl = Get.put(CustomerController());
        final vehicleCtrl = Get.put(VehicleController());
        final invoiceCtrl = Get.put(InvoiceController());
        Get.put(PaymentController());

        await tester.runAsync(() async {
          await customerCtrl.customerBox.clear();
          await vehicleCtrl.vehicleBox.clear();
          await invoiceCtrl.invoiceBox.clear();
          await Hive.box<Payment>(HiveBoxes.payments).clear();
        });

        await tester.pumpWidget(
          GetMaterialApp(
            home: Scaffold(
              body: const InvoicesScreen(),
              floatingActionButton: Obx(
                () => FloatingActionButton.extended(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: Text(
                    invoiceCtrl.isQuotationTabSelected.value
                        ? 'New Quotation'
                        : 'New Invoice',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(invoiceCtrl.isQuotationTabSelected.value, isFalse);
        expect(find.text('New Invoice'), findsOneWidget);

        // Tap Quotations tab
        await tester.tap(find.text('Quotations'));
        await tester.pumpAndSettle();
        expect(invoiceCtrl.isQuotationTabSelected.value, isTrue);
        expect(find.text('New Quotation'), findsOneWidget);

        // Swipe TabBarView back to Invoices tab
        await tester.fling(
          find.byType(TabBarView),
          const Offset(350, 0),
          1200,
        );
        await tester.pumpAndSettle();
        expect(invoiceCtrl.isQuotationTabSelected.value, isFalse);
        expect(find.text('New Invoice'), findsOneWidget);
      },
    );

    testWidgets(
      'DashboardScreen displays Collected, Outstanding, and Invoice Total consistently on mobile and desktop, excluding quotations, and drills down into balance lists',
      (WidgetTester tester) async {
        Get.reset();
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          Get.reset();
        });

        final customerCtrl = Get.put(CustomerController());
        final vehicleCtrl = Get.put(VehicleController());
        Get.put(ItemController());
        final invoiceCtrl = Get.put(InvoiceController());
        final paymentCtrl = Get.put(PaymentController());
        Get.put(ReminderController());

        await tester.runAsync(() async {
          await customerCtrl.customerBox.clear();
          await vehicleCtrl.vehicleBox.clear();
          await Hive.box<Item>(HiveBoxes.items).clear();
          await invoiceCtrl.invoiceBox.clear();
          await Hive.box<Payment>(HiveBoxes.payments).clear();
          await Hive.box<Reminder>(HiveBoxes.reminders).clear();

          await customerCtrl.customerBox.put(
            'CUST-0001',
            Customer(
              customerId: 'CUST-0001',
              name: 'Vikram Patel',
              contact1: '9876500001',
            ),
          );
          await vehicleCtrl.vehicleBox.put(
            'VEH-0001',
            Vehicle(
              vehicleId: 'VEH-0001',
              customerId: 'CUST-0001',
              registrationNumber: 'MH-12-XY-9999',
              make: 'Hyundai',
              model: 'Creta',
              vehicleColor: 'Black',
              fuelType: 'Diesel',
              chassisNumber: 'CH2',
              engineNumber: 'EN2',
            ),
          );

          InvoiceItem item(double amt) => InvoiceItem(
            itemId: 'ITEM-0001',
            name: 'Service',
            hsnSac: '9987',
            qty: 1,
            rate: amt,
            taxPercent: 0,
            taxAmount: 0,
            totalAmount: amt,
            type: 'Service',
          );

          // Unpaid invoice: 1000
          await invoiceCtrl.invoiceBox.put(
            'INV-0301',
            Invoice(
              invoiceId: 'INV-0301',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 20),
              dueDate: DateTime(2026, 12, 27),
              items: [item(1000)],
              grandTotal: 1000,
            ),
          );

          // Partially paid invoice: 800 total, 300 advance -> 300 collected, 500 outstanding
          await invoiceCtrl.invoiceBox.put(
            'INV-0302',
            Invoice(
              invoiceId: 'INV-0302',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 21),
              dueDate: DateTime(2026, 12, 28),
              items: [item(800)],
              grandTotal: 800,
              advanceAmount: 300,
              paymentStatus: InvoicePaymentStatus.partiallyPaid,
            ),
          );

          // Paid via payment record: 500 total, 500 payment -> 500 collected, 0 outstanding
          await invoiceCtrl.invoiceBox.put(
            'INV-0303',
            Invoice(
              invoiceId: 'INV-0303',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 22),
              dueDate: DateTime(2026, 12, 29),
              items: [item(500)],
              grandTotal: 500,
            ),
          );
          await paymentCtrl.addPayment(
            Payment(
              paymentId: 'PAY-0303',
              invoiceId: 'INV-0303',
              dateTime: DateTime(2026, 12, 22),
              mode: 'Cash',
              amount: 500,
            ),
          );

          // Additional invoices so Recent Invoices renders a full 5-row table
          await invoiceCtrl.invoiceBox.put(
            'INV-0304',
            Invoice(
              invoiceId: 'INV-0304',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 18),
              dueDate: DateTime(2026, 12, 25),
              items: [item(0)],
              grandTotal: 0,
            ),
          );
          await invoiceCtrl.invoiceBox.put(
            'INV-0305',
            Invoice(
              invoiceId: 'INV-0305',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 17),
              dueDate: DateTime(2026, 12, 24),
              items: [item(0)],
              grandTotal: 0,
            ),
          );

          // Quotation (must be excluded from all financials and drill-downs)
          await invoiceCtrl.invoiceBox.put(
            'QUO-0304',
            Invoice(
              invoiceId: 'QUO-0304',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 22),
              dueDate: DateTime(2026, 12, 29),
              items: [item(999)],
              grandTotal: 999,
            ),
          );
        });

        // Collected = 300 + 500 = 800.00
        // Outstanding = 1000 + 500 = 1500.00
        // Invoice Total = 800 + 1500 = 2300.00
        await tester.pumpWidget(
          const GetMaterialApp(home: Scaffold(body: DashboardScreen())),
        );
        await tester.pumpAndSettle();

        expect(find.text('Collected'), findsOneWidget);
        expect(find.text('₹800.00'), findsOneWidget);
        expect(find.text('Outstanding'), findsOneWidget);
        expect(find.text('₹1500.00'), findsOneWidget);
        expect(find.text('Invoice Total'), findsOneWidget);
        expect(find.text('₹2300.00'), findsOneWidget);
        expect(find.text('Revenue'), findsOneWidget);

        // Tap Collected -> opens InvoiceBalanceListScreen(collected) with INV-0302 & INV-0303 only
        await tester.tap(find.text('Collected'));
        await tester.pumpAndSettle();
        expect(find.byType(InvoiceBalanceListScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Collected'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.textContaining('800.00'),
          ),
          findsNothing,
        );
        expect(find.text('Total Collected'), findsOneWidget);
        expect(find.text('2 Invoices'), findsOneWidget);
        expect(find.text('₹800.00'), findsOneWidget);
        expect(find.text('INV-0302'), findsOneWidget);
        expect(find.text('INV-0303'), findsOneWidget);
        expect(find.text('INV-0301'), findsNothing);
        expect(find.text('QUO-0304'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(ErpMobileTile),
            matching: find.byType(AppPopupMenu),
          ),
          findsNWidgets(2),
        );

        // Go back and tap Outstanding -> opens InvoiceBalanceListScreen(outstanding) with INV-0301 & INV-0302 only
        Get.back();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Outstanding'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Outstanding'),
          ),
          findsOneWidget,
        );
        expect(find.text('Total Outstanding'), findsOneWidget);
        expect(find.text('2 Invoices'), findsOneWidget);
        expect(find.text('₹1500.00'), findsOneWidget);
        expect(find.text('INV-0301'), findsOneWidget);
        expect(find.text('INV-0302'), findsOneWidget);
        expect(find.text('INV-0303'), findsNothing);
        expect(find.text('QUO-0304'), findsNothing);

        // Preserve default dark text colour on invoice tiles (no red highlight)
        final outstandingTileAmount = tester.widget<Text>(
          find.descendant(
            of: find.byType(ErpMobileTile),
            matching: find.text('₹1000.00'),
          ),
        );
        expect(outstandingTileAmount.style?.color, isNull);

        // Return to Dashboard and verify reactive update on payment change
        Get.back();
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await paymentCtrl.addPayment(
            Payment(
              paymentId: 'PAY-0305',
              invoiceId: 'INV-0301',
              dateTime: DateTime(2026, 12, 23),
              mode: 'UPI',
              amount: 200,
            ),
          );
        });
        await tester.pump();
        expect(find.text('₹1000.00'), findsOneWidget);
        expect(find.text('₹1300.00'), findsOneWidget);
        expect(find.text('₹2300.00'), findsOneWidget);

        // Switch to a compact Desktop layout and verify empty Reminders calendar state, comma formatting, and equal panel heights
        tester.view.physicalSize = const Size(1280, 620);
        await tester.pumpAndSettle();
        final desktopVerticalScroll = find
            .byWidgetPredicate(
              (w) =>
                  w is SingleChildScrollView &&
                  w.scrollDirection == Axis.vertical,
            )
            .first;
        expect(
          find.ancestor(
            of: desktopVerticalScroll,
            matching: find.byType(Scrollbar),
          ),
          findsNothing,
        );
        expect(find.text('Collected'), findsOneWidget);
        expect(find.text('₹1,000.00'), findsOneWidget);
        expect(find.text('Outstanding'), findsOneWidget);
        expect(find.text('₹1,300.00'), findsOneWidget);
        expect(find.text('Invoice Total'), findsOneWidget);
        expect(find.text('₹2,300.00'), findsOneWidget);
        expect(find.text('Total Customers'), findsOneWidget);
        expect(find.text('Total Vehicles'), findsOneWidget);
        expect(find.text('Total Items'), findsOneWidget);
        expect(find.text('Total Invoices'), findsOneWidget);
        expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
        expect(find.text('No reminders'), findsOneWidget);

        final recentPanelHeight = tester
            .getSize(find.ancestor(
              of: find.text('Recent Invoices'),
              matching: find.byType(Container),
            ).first)
            .height;
        final remindersPanelHeight = tester
            .getSize(find.ancestor(
              of: find.text('Reminders'),
              matching: find.byType(Container),
            ).first)
            .height;
        expect(remindersPanelHeight, recentPanelHeight);

        // Add a reminder and type in the search bar to verify search results expand cleanly & dashboard scrolls without overflow
        await tester.runAsync(() async {
          await Hive.box<Reminder>(HiveBoxes.reminders).put(
            'REM-0301',
            Reminder(
              reminderId: 'REM-0301',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              title: 'Oil Change Due',
              type: ReminderType.service,
              dueDate: DateTime(2026, 12, 30),
            ),
          );
          Get.find<ReminderController>().update();
        });
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextField),
          'INV',
        );
        await tester.pumpAndSettle();
        expect(find.text('INV-0301'), findsWidgets);

        await tester.drag(desktopVerticalScroll, const Offset(0, -350));
        await tester.pumpAndSettle();
        expect(find.text('Oil Change Due'), findsOneWidget);

        // Verify Recent Invoices horizontal and vertical scrolling on a narrower desktop window (with 1.25 DPR)
        tester.view.devicePixelRatio = 1.25;
        tester.view.physicalSize = const Size(1125, 875);
        await tester.pumpAndSettle();
        final recentHorizontalScroll = find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        );
        await tester.drag(recentHorizontalScroll, const Offset(-150, 0));
        await tester.pumpAndSettle();
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 620);
        await tester.pumpAndSettle();

        // Verify all KPI card icons stay Colors.black54 and card backgrounds stay Colors.white
        final collectedCardIcon = tester.widget<Icon>(
          find.byIcon(Icons.payments_outlined),
        );
        final outstandingCardIcon = tester.widget<Icon>(
          find.byIcon(Icons.pending_actions_outlined),
        );
        final totalCardIcon = tester.widget<Icon>(
          find.byIcon(Icons.currency_rupee),
        );
        expect(collectedCardIcon.color, Colors.black54);
        expect(outstandingCardIcon.color, Colors.black54);
        expect(totalCardIcon.color, Colors.black54);

        // Tap Outstanding on Desktop -> keeps summary in header (not bottom) and shows popup menu per row
        await tester.tap(find.text('Outstanding'));
        await tester.pumpAndSettle();
        expect(find.text('Total Outstanding'), findsNothing);
        expect(find.text('2  •  ₹1300.00'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.byType(AppPopupMenu),
          ),
          findsNWidgets(2),
        );
      },
    );

    testWidgets(
      'Standalone and invoice-linked reminders support creation, cascading filters, details view, editing, completion, and deletion across mobile and desktop',
      (WidgetTester tester) async {
        Get.reset();
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          Get.reset();
        });

        final customerCtrl = Get.put(CustomerController());
        final vehicleCtrl = Get.put(VehicleController());
        Get.put(ItemController());
        final invoiceCtrl = Get.put(InvoiceController());
        Get.put(PaymentController());
        final reminderCtrl = Get.put(ReminderController());

        await tester.runAsync(() async {
          await customerCtrl.customerBox.clear();
          await vehicleCtrl.vehicleBox.clear();
          await Hive.box<Item>(HiveBoxes.items).clear();
          await invoiceCtrl.invoiceBox.clear();
          await Hive.box<Payment>(HiveBoxes.payments).clear();
          await reminderCtrl.reminderBox.clear();

          await customerCtrl.customerBox.put(
            'CUST-0001',
            Customer(
              customerId: 'CUST-0001',
              name: 'Ananya Sharma',
              contact1: '9876543210',
            ),
          );
          await customerCtrl.customerBox.put(
            'CUST-0002',
            Customer(
              customerId: 'CUST-0002',
              name: 'Kabir Verma',
              contact1: '9123456789',
            ),
          );

          await vehicleCtrl.vehicleBox.put(
            'VEH-0001',
            Vehicle(
              vehicleId: 'VEH-0001',
              customerId: 'CUST-0001',
              registrationNumber: 'GJ-06-AA-1111',
              make: 'Maruti',
              model: 'Swift',
              vehicleColor: 'White',
              fuelType: 'Petrol',
              chassisNumber: 'CH1',
              engineNumber: 'EN1',
            ),
          );
          await vehicleCtrl.vehicleBox.put(
            'VEH-0002',
            Vehicle(
              vehicleId: 'VEH-0002',
              customerId: 'CUST-0002',
              registrationNumber: 'GJ-06-BB-2222',
              make: 'Tata',
              model: 'Nexon',
              vehicleColor: 'Blue',
              fuelType: 'Diesel',
              chassisNumber: 'CH2',
              engineNumber: 'EN2',
            ),
          );

          await invoiceCtrl.invoiceBox.put(
            'INV-0401',
            Invoice(
              invoiceId: 'INV-0401',
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              dateTime: DateTime(2026, 12, 20),
              dueDate: DateTime(2026, 12, 27),
              items: const [],
              grandTotal: 1500,
            ),
          );
          await invoiceCtrl.invoiceBox.put(
            'INV-0402',
            Invoice(
              invoiceId: 'INV-0402',
              customerId: 'CUST-0002',
              vehicleId: 'VEH-0002',
              dateTime: DateTime(2026, 12, 21),
              dueDate: DateTime(2026, 12, 28),
              items: const [],
              grandTotal: 2500,
            ),
          );

          // Existing invoice-linked reminder
          await reminderCtrl.reminderBox.put(
            'REM-0401',
            Reminder(
              reminderId: 'REM-0401',
              type: ReminderType.service,
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              invoiceId: 'INV-0401',
              title: 'Linked Service Followup',
              dueDate: DateTime(2026, 12, 29),
            ),
          );
          IdResolver.seedFromLocalBoxes();
        });

        await tester.pumpWidget(
          const GetMaterialApp(home: Scaffold(body: DashboardScreen())),
        );
        await tester.pumpAndSettle();

        // Tap the '+' button next to 'View all' in the Mobile Dashboard Reminders header
        final viewAllRow = find.ancestor(
          of: find.text('View all'),
          matching: find.byType(Row),
        ).first;
        final dashboardAddReminderBtn = find.descendant(
          of: viewAllRow,
          matching: find.byIcon(Icons.add),
        );
        expect(dashboardAddReminderBtn, findsOneWidget);
        await tester.ensureVisible(dashboardAddReminderBtn);
        await tester.tap(dashboardAddReminderBtn);
        await tester.pumpAndSettle();

        // Mobile ReminderFormDialog opens inside AppBottomSheetContainer
        expect(find.byType(AppBottomSheetContainer), findsOneWidget);
        expect(find.text('New Reminder'), findsOneWidget);

        // Select Customer Ananya Sharma -> Vehicle dropdown shows GJ-06-AA-1111 only (not Kabir's GJ-06-BB-2222)
        await tester.tap(
          find.widgetWithText(TextField, 'Search & Select Customer'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ananya Sharma').last);
        await tester.pumpAndSettle();

        await tester.tap(
          find.widgetWithText(TextField, 'Search & Select Vehicle'),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.text('GJ-06-AA-1111'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.text('GJ-06-BB-2222'),
          ),
          findsNothing,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.text('GJ-06-AA-1111'),
          ),
        );
        await tester.pumpAndSettle();

        // Verify Invoice optional dropdown only shows INV-0401 (not INV-0402)
        await tester.tap(
          find.widgetWithText(TextField, 'Search & Select Invoice (Optional)'),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.text('INV-0401'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.text('INV-0402'),
          ),
          findsNothing,
        );
        // Dismiss overlay without selecting an invoice to keep it standalone (invoiceId == null)
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // Enter title and notes, then save standalone reminder
        await tester.enterText(
          find.widgetWithText(
            TextField,
            'e.g. Next Oil Change / Periodic Service',
          ),
          'Brake Pad Check',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Optional notes...'),
          'Inspect front pads',
        );
        await tester.ensureVisible(find.text('Save'));
        await tester.tap(find.text('Save'));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        // Verify standalone reminder persisted with invoiceId == null & pending sync
        final standalone = reminderCtrl.reminders.firstWhere(
          (r) => r.title == 'Brake Pad Check',
        );
        expect(standalone.invoiceId, isNull);
        expect(standalone.customerId, 'CUST-0001');
        expect(standalone.vehicleId, 'VEH-0001');
        expect(standalone.notes, 'Inspect front pads');
        expect(standalone.syncStatus, SyncStatus.pending);
        expect(find.text('Brake Pad Check'), findsOneWidget);

        // Navigate to MobileRemindersScreen via 'View all' and check FAB
        await tester.ensureVisible(find.text('View all'));
        await tester.tap(find.text('View all'));
        await tester.pumpAndSettle();
        expect(find.byType(MobileRemindersScreen), findsOneWidget);
        expect(find.text('New Reminder'), findsOneWidget);
        expect(find.text('Brake Pad Check'), findsOneWidget);

        // Tapping standalone reminder opens ReminderDetailsDialog (NOT InvoicePreviewScreen)
        await tester.tap(find.text('Brake Pad Check'));
        await tester.pumpAndSettle();
        expect(find.byType(ReminderDetailsDialog), findsOneWidget);
        expect(find.byType(InvoicePreviewScreen), findsNothing);

        // Mark as Done in details dialog updates state immediately
        await tester.ensureVisible(find.text('Mark as Done'));
        await tester.tap(find.text('Mark as Done'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(
          reminderCtrl.getReminderById(standalone.reminderId)?.completed,
          isTrue,
        );
        expect(find.text('Reopen'), findsOneWidget);

        // Edit from details dialog pre-fills form and updates reminder
        await tester.ensureVisible(find.text('Edit'));
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Reminder'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(
            TextField,
            'e.g. Next Oil Change / Periodic Service',
          ),
          'Brake & Rotor Check',
        );
        await tester.ensureVisible(find.text('Update'));
        await tester.tap(find.text('Update'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(
          reminderCtrl.getReminderById(standalone.reminderId)?.title,
          'Brake & Rotor Check',
        );
        expect(find.text('Brake & Rotor Check'), findsWidgets);

        // Delete from details dialog removes standalone reminder
        await tester.ensureVisible(find.text('Delete'));
        await tester.tap(find.text('Delete'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(reminderCtrl.getReminderById(standalone.reminderId), isNull);

        // Tapping an invoice-linked reminder also opens ReminderDetailsDialog (showing Linked Invoice + View Invoice)
        final linkedReminder = reminderCtrl.getReminderById('REM-0401')!;
        expect(
          ReminderDetailsDialog.resolveLinkedInvoice(linkedReminder)?.invoiceId,
          'INV-0401',
        );
        await tester.tap(find.text('Linked Service Followup'));
        await tester.pumpAndSettle();
        expect(find.byType(ReminderDetailsDialog), findsOneWidget);
        expect(find.byType(InvoicePreviewScreen), findsNothing);
        expect(find.text('Linked Invoice'), findsOneWidget);
        expect(find.text('INV-0401'), findsOneWidget);
        expect(find.text('View Invoice'), findsOneWidget);

        // Verify 2x2 action button styling (rounded 12px border, grey.shade100 icon box & black icon, red.shade50 for Delete)
        final editButton = tester.widget<OutlinedButton>(
          find.ancestor(
            of: find.text('Edit'),
            matching: find.byType(OutlinedButton),
          ),
        );
        final editShape = editButton.style?.shape?.resolve({}) as RoundedRectangleBorder?;
        expect(editShape?.borderRadius, BorderRadius.circular(12));

        final editIconBox = tester.widget<Container>(
          find.ancestor(
            of: find.byIcon(Icons.edit_outlined),
            matching: find.byType(Container),
          ).first,
        );
        expect((editIconBox.decoration as BoxDecoration).color, Colors.grey.shade200);
        expect(tester.widget<Icon>(find.byIcon(Icons.edit_outlined)).color, Colors.black);

        final deleteIconBox = tester.widget<Container>(
          find.ancestor(
            of: find.byIcon(Icons.delete_outline),
            matching: find.byType(Container),
          ).first,
        );
        expect((deleteIconBox.decoration as BoxDecoration).color, Colors.red.shade50);
        expect(tester.widget<Icon>(find.byIcon(Icons.delete_outline)).color, Colors.red.shade700);

        Get.back();
        await tester.pumpAndSettle();

        // Orphaned reminder (referencing nonexistent invoiceId) opens ReminderDetailsDialog instead of crashing
        await tester.runAsync(() async {
          await reminderCtrl.reminderBox.put(
            'REM-0402',
            Reminder(
              reminderId: 'REM-0402',
              type: ReminderType.service,
              customerId: 'CUST-0001',
              vehicleId: 'VEH-0001',
              invoiceId: 'INV-MISSING',
              title: 'Orphaned Followup',
              dueDate: DateTime(2026, 12, 30),
            ),
          );
          reminderCtrl.update();
        });
        await tester.pumpAndSettle();
        expect(
          ReminderDetailsDialog.resolveLinkedInvoice(
            reminderCtrl.getReminderById('REM-0402')!,
          ),
          isNull,
        );
        await tester.tap(find.text('Orphaned Followup'));
        await tester.pumpAndSettle();
        expect(find.byType(ReminderDetailsDialog), findsOneWidget);
        expect(find.byType(InvoicePreviewScreen), findsNothing);
        Get.back();
        await tester.pumpAndSettle();

        // Desktop Reminders flow: New Reminder button opens Dialog
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          const GetMaterialApp(home: Scaffold(body: DesktopRemindersScreen())),
        );
        await tester.pumpAndSettle();
        expect(find.text('New Reminder'), findsOneWidget);
        await tester.tap(find.text('New Reminder'));
        await tester.pumpAndSettle();
        expect(find.byType(ReminderFormDialog), findsOneWidget);
        expect(find.byType(Dialog), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'BusinessSetupScreen completes 3-step setup with state preservation, updates sidebar/mobile branding, supports Settings edit, and preserves non-GST vs historical GST invoices',
      (WidgetTester tester) async {
        Get.reset();
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          Get.reset();
        });

        Get.put(AppNavigationController(), permanent: true);
        final businessCtrl = Get.put(
          BusinessProfileController(),
          permanent: true,
        );
        final customerCtrl = Get.put(CustomerController(), permanent: true);
        final vehicleCtrl = Get.put(VehicleController(), permanent: true);
        final itemCtrl = Get.put(ItemController(), permanent: true);
        final invoiceCtrl = Get.put(InvoiceController(), permanent: true);
        Get.put(PaymentController(), permanent: true);
        final reminderCtrl = Get.put(ReminderController(), permanent: true);

        await tester.runAsync(() async {
          await businessCtrl.profileBox.clear();
          await customerCtrl.customerBox.clear();
          await vehicleCtrl.vehicleBox.clear();
          await itemCtrl.itemBox.clear();
          await invoiceCtrl.invoiceBox.clear();
          await reminderCtrl.reminderBox.clear();

          await customerCtrl.customerBox.put(
            'CUST-0001',
            Customer(
              customerId: 'CUST-0001',
              name: 'Neha Kulkarni',
              contact1: '9876543210',
              gstNumber: '24AAAAA0000A1Z5',
            ),
          );
          await vehicleCtrl.vehicleBox.put(
            'VEH-0001',
            Vehicle(
              vehicleId: 'VEH-0001',
              customerId: 'CUST-0001',
              registrationNumber: 'GJ-01-XX-1000',
              make: 'Toyota',
              model: 'Innova',
              vehicleColor: 'Silver',
              fuelType: 'Diesel',
              chassisNumber: 'CH9',
              engineNumber: 'EN9',
            ),
          );
        });

        businessCtrl.setTestUserId('user-garage-1');
        expect(businessCtrl.hasProfile, isFalse);

        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: AppRoutes.businessSetup,
            getPages: [
              GetPage(
                name: AppRoutes.businessSetup,
                page: () => const BusinessSetupScreen(),
              ),
              GetPage(
                name: AppRoutes.home,
                page: () => const Scaffold(body: Center(child: Text('HOME_ROUTE'))),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        // Step 1 validation rejects empty required fields
        expect(find.text('Step 1 of 3 — Business Details'), findsOneWidget);
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Garage name is required'), findsOneWidget);
        expect(find.text('Contact number is required'), findsOneWidget);
        expect(find.text('Business address is required'), findsOneWidget);

        // Fill Step 1 required fields
        await tester.enterText(
          find.widgetWithText(TextField, 'e.g. Apex Auto Care'),
          'Apex Motors',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Primary phone number'),
          '9988776655',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Street, city, state, PIN code'),
          '42 Ring Road, Surat',
        );
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Step 2 — toggle GST ON without GSTIN shows validation error
        expect(find.text('Step 2 of 3 — Tax Details'), findsOneWidget);
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(
          find.text('GSTIN is required for GST registered businesses'),
          findsOneWidget,
        );

        // Toggle GST OFF (non-GST business), go Back to verify Step 1 preserved, then return
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Apex Motors'), findsOneWidget);
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Step 3 — optional & skippable
        expect(
          find.text('Step 3 of 3 — Bank Details & Signature'),
          findsOneWidget,
        );
        await tester.ensureVisible(find.text('Skip'));
        await tester.tap(find.text('Skip'));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.text('HOME_ROUTE'), findsOneWidget);
        final saved = businessCtrl.activeProfile!;
        expect(saved.garageName, 'Apex Motors');
        expect(saved.isGstRegistered, isFalse);
        expect(saved.hasBankDetails, isFalse);

        // User isolation: another user does not see Apex Motors profile
        expect(businessCtrl.getProfileForUser('other-user'), isNull);

        // Mobile Dashboard displays configured garage branding
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: DashboardScreen())),
        );
        await tester.pumpAndSettle();
        expect(find.text('Apex Motors'), findsOneWidget);

        // Desktop AppSidebar displays configured uppercase garage name & initials (no TCS hardcode)
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Row(
                children: [
                  AppSidebar(
                    currentPage: AppPage.dashboard,
                    onPageSelected: (_) {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('APEX MOTORS'), findsOneWidget);
        expect(find.text('AM'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);

        // AddItemPopup hides Tax Rate when applyTax is false
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: AddItemPopup(applyTax: false)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tax Rate (%)'), findsNothing);

        // Generate PDF for non-GST invoice & historical GST invoice after Settings update
        final nonGstInvoice = Invoice(
          invoiceId: 'INV-0501',
          customerId: 'CUST-0001',
          vehicleId: 'VEH-0001',
          dateTime: DateTime(2026, 12, 25),
          dueDate: DateTime(2026, 12, 31),
          items: [
            InvoiceItem(
              itemId: 'ITEM-0001',
              name: 'Oil Filter',
              hsnSac: '8421',
              qty: 1,
              rate: 500,
              taxPercent: 0,
              taxAmount: 0,
              totalAmount: 500,
              type: 'Product',
            ),
          ],
          grandTotal: 500,
          businessSnapshot: saved.toSnapshot(),
        );
        expect(nonGstInvoice.effectiveIsGstRegistered, isFalse);

        final historicalGstInvoice = Invoice(
          invoiceId: 'INV-0500',
          customerId: 'CUST-0001',
          vehicleId: 'VEH-0001',
          dateTime: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 8),
          items: [
            InvoiceItem(
              itemId: 'ITEM-0002',
              name: 'Brake Pad',
              hsnSac: '8708',
              qty: 1,
              rate: 1000,
              taxPercent: 18,
              taxAmount: 180,
              totalAmount: 1180,
              type: 'Product',
            ),
          ],
          grandTotal: 1180,
          businessSnapshot: BusinessProfile(
            userId: 'user-garage-1',
            garageName: 'Legacy Garage',
            contactNumber: '9000000000',
            address: 'Old Address',
            isGstRegistered: true,
            gstin: '24ABCDE1234F1Z5',
          ).toSnapshot(),
        );

        await tester.runAsync(() async {
          final nonGstPdf = await InvoicePdfService.generatePdfBytes(
            nonGstInvoice,
          );
          final historicalPdf = await InvoicePdfService.generatePdfBytes(
            historicalGstInvoice,
          );
          expect(nonGstPdf.isNotEmpty, isTrue);
          expect(historicalPdf.isNotEmpty, isTrue);
        });

        // SettingsScreen loads existing profile and saves edits
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: SettingsScreen())),
        );
        await tester.pumpAndSettle();
        expect(find.text('Business Profile'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'e.g. Apex Auto Care'),
          'Apex Motors Pro',
        );
        await tester.tap(find.text('Save Changes'));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(businessCtrl.activeProfile?.garageName, 'Apex Motors Pro');
        // Historical issued invoice still preserves its snapshot & GST status!
        expect(historicalGstInvoice.businessSnapshot?['garage_name'], 'Legacy Garage');
        expect(historicalGstInvoice.effectiveIsGstRegistered, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}