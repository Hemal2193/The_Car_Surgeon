// ignore_for_file: deprecated_member_use

import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart' show rootBundle, MethodChannel;
import 'package:get/get.dart';
import 'package:number_to_words_english/number_to_words_english.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'dart:io';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tcs/controllers/customer_controller.dart';
import 'package:tcs/controllers/vehicle_controller.dart';
import 'package:tcs/controllers/reminder_controller.dart';
import 'package:printing/printing.dart';
import 'package:tcs/controllers/business_profile_controller.dart';
import 'package:tcs/models/business_profile_model.dart';
import 'package:tcs/models/customer_model.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:win32/win32.dart';
import '../utils/billing_document_type.dart';
import '../models/invoice_model.dart';

class InvoicePdfService {
  static Uint8List? _cachedLogo;

  static Future<Uint8List> _loadLocalImageBytes(String? path) async {
    if (path != null && path.trim().isNotEmpty) {
      try {
        final file = File(path);
        if (await file.exists()) {
          return await file.readAsBytes();
        }
      } catch (_) {}
    }
    return Uint8List(0);
  }

  static Future<Uint8List> _getLogo(
    Invoice invoice,
    BusinessProfile business,
    BusinessProfile? activeProfile,
  ) async {
    final localBytes = await _loadLocalImageBytes(business.localLogoPath);
    if (localBytes.isNotEmpty) return localBytes;

    // Preserve legacy asset logo only for pre-setup legacy invoices.
    if (invoice.businessSnapshot == null && activeProfile == null) {
      if (_cachedLogo != null) return _cachedLogo!;
      try {
        _cachedLogo = (await rootBundle.load(
          'assets/logo.jpeg',
        )).buffer.asUint8List();
      } catch (_) {
        _cachedLogo = Uint8List(0);
      }
      return _cachedLogo!;
    }
    return Uint8List(0);
  }

  static BusinessProfile _resolveBusinessForInvoice(
    Invoice invoice,
    BusinessProfile? activeProfile,
  ) {
    final snapshot = invoice.businessSnapshot;
    if (snapshot != null) {
      final resolved = BusinessProfile.fromSnapshot(snapshot);
      if (activeProfile != null) {
        if (resolved.logoUrl == activeProfile.logoUrl ||
            resolved.logoUrl == null) {
          resolved.localLogoPath = activeProfile.localLogoPath;
        }
        if (resolved.signatureUrl == activeProfile.signatureUrl ||
            resolved.signatureUrl == null) {
          resolved.localSignaturePath = activeProfile.localSignaturePath;
        }
      }
      return resolved;
    }

    if (activeProfile != null) {
      return BusinessProfile(
        userId: activeProfile.userId,
        garageName: activeProfile.garageName,
        tagline: activeProfile.tagline,
        contactNumber: activeProfile.contactNumber,
        altContactNumber: activeProfile.altContactNumber,
        email: activeProfile.email,
        address: activeProfile.address,
        isGstRegistered: invoice.effectiveIsGstRegistered || activeProfile.isGstRegistered,
        gstin: activeProfile.gstin,
        panNumber: activeProfile.panNumber,
        bankName: activeProfile.bankName,
        accountHolderName: activeProfile.accountHolderName,
        accountNumber: activeProfile.accountNumber,
        ifscCode: activeProfile.ifscCode,
        logoUrl: activeProfile.logoUrl,
        localLogoPath: activeProfile.localLogoPath,
        signatureUrl: activeProfile.signatureUrl,
        localSignaturePath: activeProfile.localSignaturePath,
      );
    }

    return BusinessProfile(
      userId: '',
      garageName: 'The Car Surgeon',
      tagline: 'A Multibrand Car & Bike Workshop',
      contactNumber: '7069779966',
      email: 'thecarsurgeonbaroda@gmail.com',
      address: 'Laxmipura, Vadodara, Gujarat 390021',
      isGstRegistered: invoice.effectiveIsGstRegistered,
      gstin: '24ABWPW0365P1ZO',
      panNumber: 'ABWPW0365P',
      bankName: 'The Car Surgeon',
      accountHolderName: 'The Car Surgeon',
      accountNumber: '1234567890',
      ifscCode: 'SBIN0001234',
    );
  }

  // =====================================================
  // CREATE PDF DOCUMENT
  // =====================================================
  static pw.Document _buildPdfDocument(
    Invoice invoice,
    BusinessProfile business,
    Uint8List logoBytes,
    Uint8List signatureBytes,
  ) {
    final pdf = pw.Document();
    final isGst = business.isGstRegistered;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginBottom: 0,
          marginTop: 0,
          marginLeft: 0,
          marginRight: 0,
        ),

        margin: const pw.EdgeInsets.all(24),

        build: (context) => [
          _buildHeader(invoice, business, logoBytes, isGst: isGst),

          pw.SizedBox(height: 20),

          _buildCustomerBlock(invoice, isGst: isGst),

          pw.SizedBox(height: 20),

          _buildItemsTable(invoice, isGst: isGst),

          if (isGst) ...[
            pw.SizedBox(height: 20),
            _buildTaxSummaryTable(invoice),
          ],

          pw.SizedBox(height: 20),

          _buildAmountInWords(invoice),

          pw.SizedBox(height: 20),

          if (business.hasBankDetails)
            pw.Table(
              columnWidths: {
                0: const pw.FlexColumnWidth(),
                1: const pw.FixedColumnWidth(20),
                2: const pw.FlexColumnWidth(),
              },
              children: [
                pw.TableRow(
                  verticalAlignment: pw.TableCellVerticalAlignment.full,
                  children: [
                    _buildBankDetails(business),
                    pw.SizedBox(),
                    _buildSignature(business, signatureBytes),
                  ],
                ),
              ],
            )
          else
            _buildSignature(business, signatureBytes),
        ],

        footer: (context) => _buildFooter(invoice, business),
      ),
    );

    return pdf;
  }

  // =====================================================
  // PDF BYTES (FOR PREVIEW)
  // =====================================================
  static Future<Uint8List> generatePdfBytes(Invoice invoice) async {
    final activeProfile = Get.isRegistered<BusinessProfileController>()
        ? Get.find<BusinessProfileController>().activeProfile
        : null;
    final business = _resolveBusinessForInvoice(invoice, activeProfile);
    final logoBytes = await _getLogo(invoice, business, activeProfile);
    final signatureBytes = await _loadLocalImageBytes(
      business.localSignaturePath,
    );
    final pdf = _buildPdfDocument(invoice, business, logoBytes, signatureBytes);

    return pdf.save();
  }

  // =====================================================
  // SHARE PDF (uses share_plus for mobile, printing for desktop)
  // =====================================================
  static Future<void> shareInvoicePdf(
    Invoice invoice, {
    bool isMobile = false,
  }) async {
    final bytes = await generatePdfBytes(invoice);

    if (isMobile) {
      // Write to temp file, then share via share_plus
      final tempDir = Directory.systemTemp;
      final tempFile = File('${tempDir.path}/${invoice.invoiceId}.pdf');
      await tempFile.writeAsBytes(bytes);

      await Share.shareXFiles([
        XFile(tempFile.path, mimeType: 'application/pdf'),
      ], subject: 'Invoice ${invoice.invoiceId}');
    } else {
      await Printing.sharePdf(
        bytes: bytes,
        filename: '${invoice.invoiceId}.pdf',
      );
    }
  }

  // =====================================================
  // SHARE VIA WHATSAPP – DESKTOP
  // Saves PDF to Desktop/TCS_Invoices folder,
  // opens WhatsApp Web, and returns the saved file path.
  // =====================================================
  static Future<String?> shareInvoiceViaWhatsApp(
    Invoice invoice,
    Customer? customer,
  ) async {
    final bytes = await generatePdfBytes(invoice);
    final mobileNo = customer?.contact1;

    // Save to Desktop/TCS_Invoices/
    final desktop = Directory(
      '${Platform.environment['USERPROFILE']}\\Desktop',
    );

    final tcsDir = Directory('${desktop.path}\\TCS_Invoices');

    if (!await tcsDir.exists()) {
      await tcsDir.create(recursive: true);
    }

    final pdfFile = File('${tcsDir.path}\\${invoice.invoiceId}.pdf');

    await pdfFile.writeAsBytes(bytes);

    final savedPath = pdfFile.path;

    if (mobileNo != null && mobileNo.trim().isNotEmpty) {
      String phone = mobileNo.replaceAll(RegExp(r'[^0-9]'), '');
      if (phone.startsWith('91') && phone.length > 10) {
        phone = phone.substring(phone.length - 10);
      } else if (phone.startsWith('0') && phone.length == 11) {
        phone = phone.substring(1);
      }

      if (phone.isNotEmpty) {
        await Pasteboard.writeFiles([savedPath]);

        final whatsappUri = 'whatsapp://send?phone=91$phone'.toNativeUtf16();
        final open = 'open'.toNativeUtf16();

        int result = 0;
        try {
          result = ShellExecute(
            0,
            open,
            whatsappUri,
            nullptr,
            nullptr,
            SW_SHOWNORMAL,
          );
        } catch (_) {
          result = 0;
        } finally {
          calloc.free(open);
          calloc.free(whatsappUri);
        }

        // ShellExecute returns <= 32 if it failed
        if (result <= 32) {
          await launchUrl(
            Uri.parse('https://wa.me/91$phone'),
            mode: LaunchMode.externalApplication,
          );
        }
      }
    }

    return savedPath;
  }

  // =====================================================
  // DOWNLOAD PDF – DESKTOP (file picker)
  // =====================================================
  static Future<void> generateInvoicePdf(Invoice invoice) async {
    final bytes = await generatePdfBytes(invoice);

    const XTypeGroup pdfTypeGroup = XTypeGroup(
      label: 'PDF',
      extensions: ['pdf'],
    );

    final String? path = await getSaveLocation(
      acceptedTypeGroups: [pdfTypeGroup],
      suggestedName: '${invoice.invoiceId}.pdf',
    ).then((location) => location?.path);

    if (path == null) {
      return;
    }

    final file = File(path);
    await file.writeAsBytes(bytes);
  }

  // =====================================================
  // DOWNLOAD PDF – MOBILE (saves to Downloads/TCS via platform channel)
  // =====================================================
  static const _channel = MethodChannel('com.example.tcs/download');

  static Future<String?> downloadInvoicePdfMobile(Invoice invoice) async {
    final bytes = await generatePdfBytes(invoice);

    final result = await _channel.invokeMethod<String>('saveToDownloads', {
      'fileName': '${invoice.invoiceId}.pdf',
      'fileBytes': bytes,
      'subFolder': 'TCS',
    });

    return result;
  }

  // =====================================================
  // HEADER
  // =====================================================
  static pw.Widget _buildHeader(
    Invoice invoice,
    BusinessProfile business,
    Uint8List logoBytes, {
    required bool isGst,
  }) {
    final vehicleController = Get.find<VehicleController>();
    final reminderCtrl = Get.find<ReminderController>();

    final vehicle = vehicleController.getVehicleById(invoice.vehicleId);
    final reminder = reminderCtrl.getReminderByInvoiceId(invoice.invoiceId);
    final isQuotation = BillingDocumentType.isQuotation(invoice.invoiceId);
    final documentTitle = isQuotation
        ? 'QUOTATION'
        : (isGst ? 'TAX INVOICE' : 'INVOICE');
    final contactText =
        (business.altContactNumber != null &&
            business.altContactNumber!.trim().isNotEmpty)
        ? '${business.contactNumber} / ${business.altContactNumber!.trim()}'
        : business.contactNumber;

    return pw.Container(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Row(
                children: [
                  pw.Text(documentTitle),
                  pw.SizedBox(width: 7),
                  if (!isQuotation && isGst)
                    pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey),
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(
                          "ORIGINAL FOR RECIPIENT",
                          style: pw.TextStyle(fontSize: 8),
                        ),
                      ),
                    ),
                ],
              ),
              if (business.tagline != null &&
                  business.tagline!.trim().isNotEmpty)
                pw.Text(business.tagline!.trim()),
            ],
          ),
          pw.SizedBox(height: 5),
          //Section 1
          pw.Container(
            width: double.infinity,
            constraints: const pw.BoxConstraints(minHeight: 100),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Padding(
              padding: const pw.EdgeInsets.all(10),
              child: pw.Table(
                columnWidths: const {
                  0: pw.FlexColumnWidth(3),
                  1: pw.FlexColumnWidth(2),
                },
                border: const pw.TableBorder(
                  verticalInside: pw.BorderSide(
                    color: PdfColors.grey,
                    width: 1.2,
                  ),
                ),
                children: [
                  pw.TableRow(
                    verticalAlignment: pw.TableCellVerticalAlignment.full,
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(right: 12),
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                          pw.Container(
                            width: 74,
                            height: 74,
                            decoration: pw.BoxDecoration(
                              color: PdfColors.black,
                              border: pw.Border.all(),
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: logoBytes.isNotEmpty
                                ? pw.Padding(
                                    padding: const pw.EdgeInsets.all(4),
                                    child: pw.ClipRRect(
                                      horizontalRadius: 4,
                                      verticalRadius: 4,
                                      child: pw.Image(
                                        pw.MemoryImage(logoBytes),
                                        width: 66,
                                        height: 66,
                                      ),
                                    ),
                                  )
                                : pw.Center(
                                    child: pw.Text(
                                      business.initials,
                                      style: pw.TextStyle(
                                        color: PdfColors.white,
                                        fontSize: 22,
                                        fontWeight: pw.FontWeight.bold,
                                      ),
                                    ),
                                  ),
                          ),
                          pw.SizedBox(width: 10),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  business.garageName,
                                  style: pw.TextStyle(
                                    fontSize: 12,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.Text(
                                  business.address,
                                  style: pw.TextStyle(
                                    color: PdfColors.grey900,
                                    fontSize: 9,
                                  ),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Wrap(
                                  spacing: 14,
                                  runSpacing: 3,
                                  children: [
                                    if (isGst &&
                                        business.gstin != null &&
                                        business.gstin!.trim().isNotEmpty)
                                      pw.RichText(
                                        text: pw.TextSpan(
                                          children: [
                                            pw.TextSpan(
                                              text: "GSTIN: \n",
                                              style: pw.TextStyle(
                                                fontWeight: pw.FontWeight.bold,
                                                fontSize: 9,
                                              ),
                                            ),
                                            pw.TextSpan(
                                              text: business.gstin!.trim(),
                                              style: pw.TextStyle(
                                                fontWeight:
                                                    pw.FontWeight.normal,
                                                fontSize: 10,
                                                color: PdfColors.grey900,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    pw.RichText(
                                      text: pw.TextSpan(
                                        children: [
                                          pw.TextSpan(
                                            text: "Contact: \n",
                                            style: pw.TextStyle(
                                              fontWeight: pw.FontWeight.bold,
                                              fontSize: 9,
                                            ),
                                          ),
                                          pw.TextSpan(
                                            text: contactText,
                                            style: pw.TextStyle(
                                              fontWeight: pw.FontWeight.normal,
                                              fontSize: 10,
                                              color: PdfColors.grey900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if ((business.panNumber != null &&
                                        business.panNumber!.trim().isNotEmpty) ||
                                    (business.email != null &&
                                        business.email!.trim().isNotEmpty)) ...[
                                  pw.SizedBox(height: 3),
                                  pw.Wrap(
                                    spacing: 14,
                                    runSpacing: 3,
                                    children: [
                                      if (business.panNumber != null &&
                                          business.panNumber!.trim().isNotEmpty)
                                        pw.RichText(
                                          text: pw.TextSpan(
                                            children: [
                                              pw.TextSpan(
                                                text: "PAN No: \n",
                                                style: pw.TextStyle(
                                                  fontWeight:
                                                      pw.FontWeight.bold,
                                                  fontSize: 9,
                                                ),
                                              ),
                                              pw.TextSpan(
                                                text:
                                                    business.panNumber!.trim(),
                                                style: pw.TextStyle(
                                                  fontWeight:
                                                      pw.FontWeight.normal,
                                                  fontSize: 10,
                                                  color: PdfColors.grey900,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (business.email != null &&
                                          business.email!.trim().isNotEmpty)
                                        pw.RichText(
                                          text: pw.TextSpan(
                                            children: [
                                              pw.TextSpan(
                                                text: "Email: \n",
                                                style: pw.TextStyle(
                                                  fontWeight:
                                                      pw.FontWeight.bold,
                                                  fontSize: 9,
                                                ),
                                              ),
                                              pw.TextSpan(
                                                text: business.email!.trim(),
                                                style: pw.TextStyle(
                                                  fontWeight:
                                                      pw.FontWeight.normal,
                                                  fontSize: 10,
                                                  color: PdfColors.grey900,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(left: 12),
                        child: pw.Center(
                      child: pw.Table(
                        columnWidths: {
                          0: const pw.FlexColumnWidth(),
                          1: const pw.FlexColumnWidth(),
                          2: const pw.FlexColumnWidth(),
                        },
                        children: [
                          // Invoice labels
                          pw.TableRow(
                            children: [
                              pw.Center(
                                child: pw.Text(
                                  "Invoice ID",
                                  style: pw.TextStyle(fontSize: 9),
                                ),
                              ),
                              pw.Center(
                                child: pw.Text(
                                  "Invoice Date",
                                  style: pw.TextStyle(fontSize: 9),
                                ),
                              ),
                              pw.Center(
                                child: pw.Text(
                                  "Due Date",
                                  style: pw.TextStyle(fontSize: 9),
                                ),
                              ),
                            ],
                          ),

                          // Invoice values
                          pw.TableRow(
                            children: [
                              pw.Center(
                                child: pw.Text(
                                  invoice.invoiceId.toString(),
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 8,
                                  ),
                                ),
                              ),
                              pw.Center(
                                child: pw.Text(
                                  "${invoice.dateTime.day.toString().padLeft(2, '0')}-"
                                  "${invoice.dateTime.month.toString().padLeft(2, '0')}-"
                                  "${(invoice.dateTime.year % 100).toString().padLeft(2, '0')}",
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 8,
                                  ),
                                ),
                              ),
                              pw.Center(
                                child: pw.Text(
                                  reminder != null
                                      ? "${invoice.dueDate.day.toString().padLeft(2, '0')}-"
                                            "${invoice.dueDate.month.toString().padLeft(2, '0')}-"
                                            "${(invoice.dueDate.year % 100).toString().padLeft(2, '0')}"
                                      : "-",
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 8,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // Spacer row
                          pw.TableRow(
                            children: [
                              pw.SizedBox(height: 15),
                              pw.SizedBox(height: 15),
                              pw.SizedBox(height: 15),
                            ],
                          ),

                          // Vehicle labels
                          pw.TableRow(
                            children: [
                              pw.Center(
                                child: pw.Text(
                                  "Vehicle No",
                                  style: pw.TextStyle(fontSize: 9),
                                ),
                              ),
                              pw.Center(
                                child: pw.Text(
                                  "Odometer",
                                  style: pw.TextStyle(fontSize: 9),
                                ),
                              ),
                              pw.Center(
                                child: pw.Text(
                                  "Model",
                                  style: pw.TextStyle(fontSize: 9),
                                ),
                              ),
                            ],
                          ),

                          // Vehicle values
                          pw.TableRow(
                            children: [
                              pw.Center(
                                child: pw.Text(
                                  vehicle?.registrationNumber ?? "-",
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 8,
                                  ),
                                ),
                              ),
                              pw.Center(
                                child: pw.Text(
                                  vehicle?.odoMeter ?? "-",
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 8,
                                  ),
                                ),
                              ),
                              pw.Center(
                                child: pw.Text(
                                  vehicle == null
                                      ? "-"
                                      : "${vehicle.make} ${vehicle.model}",
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 8,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    ),
                  ],
                ),
                ],
              ),
            ),
          ),

          // Section 2
          // pw.Column(
          //   crossAxisAlignment: pw.CrossAxisAlignment.end,
          //   children: [
          //     //invoice card

          //   ],
          // ),
        ],
      ),
    );
  }

  // =====================================================
  // CUSTOMER BLOCK
  // =====================================================
  static pw.Widget _buildCustomerBlock(
    Invoice invoice, {
    required bool isGst,
  }) {
    final customerController = Get.find<CustomerController>();

    final customer = customerController.getCustomerById(invoice.customerId);

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                "Bill To:",
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.Table(
                columnWidths: {
                  0: const pw.FixedColumnWidth(100), // Label
                  1: const pw.FixedColumnWidth(15), // Colon
                  2: const pw.FixedColumnWidth(220), // Value
                },
                children: [
                  _buildTableRow("Customer Name", customer?.name),
                  _buildTableRow("Contact", customer?.contact1),
                  _buildTableRow("Address", customer?.address),
                  if (isGst) _buildTableRow("GSTIN", customer?.gstNumber),
                  _buildTableRow("Pan Number", customer?.panNumber),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.TableRow _buildTableRow(String label, dynamic value) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Text(label, style: pw.TextStyle(fontSize: 11)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Text(":"),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Text(
            value?.toString() ?? "N/A",
            style: pw.TextStyle(fontSize: 11),
          ),
        ),
      ],
    );
  }

  // =====================================================
  // ITEMS TABLE
  // =====================================================
  static pw.Widget _buildItemsTable(Invoice invoice, {required bool isGst}) {
    final totalQty = invoice.items.fold<double>(
      0,
      (sum, item) => sum + item.qty,
    );

    final totalRate = invoice.items.fold<double>(
      0,
      (sum, item) => sum + (item.rate * item.qty),
    );

    final totalTax = invoice.items.fold<double>(
      0,
      (sum, item) => sum + item.taxAmount,
    );

    final totalDiscountPerItem = invoice.items.fold<double>(
      0,
      (sum, item) => sum + item.discountAmount,
    );

    final totalAmount = invoice.items.fold<double>(
      0,
      (sum, item) => sum + item.totalAmount,
    );

    // Rows that get grey background: Discount, Advance, Total, Balance
    // final int discountRowIndex = invoice.items.length + 1;
    // final int advanceRowIndex = invoice.items.length + 2;
    // final int totalRowIndex = invoice.items.length + 3;
    // final int balanceRowIndex = invoice.items.length + 4;

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: const pw.BorderRadius.only(
          topLeft: pw.Radius.circular(4),
          topRight: pw.Radius.circular(4),
          bottomLeft: pw.Radius.circular(4),
          bottomRight: pw.Radius.circular(4),
        ),
      ),
      child: pw.ClipRRect(
        horizontalRadius: 4,
        verticalRadius: 4,
        child: pw.Table.fromTextArray(
          headers: isGst
              ? const [
                  "Sr",
                  "Item",
                  "HSN",
                  "Qty",
                  "Rate",
                  "GST %",
                  "Tax",
                  "Discount",
                  "Amount",
                ]
              : const [
                  "Sr",
                  "Item",
                  "HSN",
                  "Qty",
                  "Rate",
                  "Discount",
                  "Amount",
                ],

          data: [
            // Item rows
            ...List.generate(invoice.items.length, (i) {
              final item = invoice.items[i];

              return [
                "${i + 1}",
                item.name,
                item.hsnSac ?? "-",
                item.qty.toString(),
                item.rate.toStringAsFixed(2),
                if (isGst) "${item.taxPercent.toStringAsFixed(0)}%",
                if (isGst) item.taxAmount.toStringAsFixed(2),
                item.discount.toStringAsFixed(2),
                item.totalAmount.toStringAsFixed(2),
              ];
            }),

            // Total row
            [
              "",
              "Total",
              "-",
              totalQty.toStringAsFixed(0),
              totalRate.toStringAsFixed(2),
              if (isGst) "-",
              if (isGst) totalTax.toStringAsFixed(2),
              totalDiscountPerItem.toStringAsFixed(2),
              totalAmount.toStringAsFixed(2),
            ],

            // Discount row
            [
              "",
              "Discount",
              "-",
              "-",
              "-",
              if (isGst) "-",
              if (isGst) "-",
              "-",
              invoice.discount.toStringAsFixed(2),
            ],

            // Advance row
            [
              "",
              "Advance",
              "-",
              "-",
              "-",
              if (isGst) "-",
              if (isGst) "-",
              "-",
              invoice.advanceAmount.toStringAsFixed(2),
            ],

            // Balance row
            [
              "",
              "Balance",
              "-",
              "-",
              "-",
              if (isGst) "-",
              if (isGst) "-",
              "-",
              invoice.balanceAmount.toStringAsFixed(2),
            ],
          ],

          border: pw.TableBorder(
            left: const pw.BorderSide(color: PdfColors.grey300),
            right: const pw.BorderSide(color: PdfColors.grey300),
            bottom: const pw.BorderSide(color: PdfColors.grey300),
            horizontalInside: const pw.BorderSide(color: PdfColors.grey300),
            verticalInside: const pw.BorderSide(color: PdfColors.grey300),
          ),

          headerStyle: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),

          headerDecoration: const pw.BoxDecoration(
            color: PdfColors.black,
            borderRadius: pw.BorderRadius.only(
              topLeft: pw.Radius.circular(4),
              topRight: pw.Radius.circular(4),
            ),
          ),

          cellStyle: const pw.TextStyle(fontSize: 11),

          cellAlignment: pw.Alignment.center,
          headerAlignment: pw.Alignment.center,

          oddRowDecoration: pw.BoxDecoration(color: PdfColors.grey100),

          // cellDecoration: (index, data, rowNum) {
          //   if (rowNum == discountRowIndex ||
          //       rowNum == advanceRowIndex ||
          //       rowNum == totalRowIndex ||
          //       rowNum == balanceRowIndex) {
          //     return const pw.BoxDecoration(color: PdfColors.grey200);
          //   }
          //   return const pw.BoxDecoration();
          // },
        ),
      ),
    );
  }

  // =====================================================
  // Tax Summary
  // =====================================================
  static pw.Widget _buildTaxSummaryTable(Invoice invoice) {
    final Map<String, Map<String, double>> summary = {};

    for (final item in invoice.items) {
      final hsn = item.hsnSac ?? "-";

      final taxableValue = item.taxableAmount;
      final totalTax = item.taxAmount;

      final cgstAmount = totalTax / 2;
      final sgstAmount = totalTax / 2;

      if (!summary.containsKey(hsn)) {
        summary[hsn] = {
          'taxable': 0,
          'cgst': 0,
          'sgst': 0,
          'tax': 0,
          'gstRate': item.taxPercent,
        };
      }

      summary[hsn]!['taxable'] = summary[hsn]!['taxable']! + taxableValue;

      summary[hsn]!['cgst'] = summary[hsn]!['cgst']! + cgstAmount;

      summary[hsn]!['sgst'] = summary[hsn]!['sgst']! + sgstAmount;

      summary[hsn]!['tax'] = summary[hsn]!['tax']! + totalTax;
    }

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.ClipRRect(
        horizontalRadius: 4,
        verticalRadius: 4,
        child: pw.Table.fromTextArray(
          headers: const [
            "HSN/SAC",
            "Taxable Value",
            "CGST Rate",
            "CGST Amount",
            "SGST Rate",
            "SGST Amount",
            "Total Tax Amount",
          ],

          data: summary.entries.map((entry) {
            return [
              entry.key,
              entry.value['taxable']!.toStringAsFixed(2),
              "${(entry.value['gstRate']! / 2).toStringAsFixed(0)}%",
              entry.value['cgst']!.toStringAsFixed(2),
              "${(entry.value['gstRate']! / 2).toStringAsFixed(0)}%",
              entry.value['sgst']!.toStringAsFixed(2),
              entry.value['tax']!.toStringAsFixed(2),
            ];
          }).toList(),

          border: pw.TableBorder(
            left: const pw.BorderSide(color: PdfColors.grey300),
            right: const pw.BorderSide(color: PdfColors.grey300),
            bottom: const pw.BorderSide(color: PdfColors.grey300),
            horizontalInside: const pw.BorderSide(color: PdfColors.grey300),
            verticalInside: const pw.BorderSide(color: PdfColors.grey300),
          ),

          headerStyle: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
            fontSize: 10,
          ),
          cellStyle: const pw.TextStyle(fontSize: 11),

          headerDecoration: const pw.BoxDecoration(
            color: PdfColors.black,
            borderRadius: pw.BorderRadius.only(
              topLeft: pw.Radius.circular(4),
              topRight: pw.Radius.circular(4),
            ),
          ),

          cellAlignment: pw.Alignment.center,
          headerAlignment: pw.Alignment.center,
        ),
      ),
    );
  }

  static pw.Widget _buildAmountInWords(Invoice invoice) {
    final safeAmount = invoice.grandTotal < 0 ? 0 : invoice.grandTotal.round();
    final amountInWords =
        NumberToWords.convert('en', safeAmount).capitalize ?? '';
    return pw.Container(
      width: double.infinity,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Padding(
        padding: const pw.EdgeInsets.all(10),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text("Amount in Words"),
            pw.Text(
              amountInWords,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildBankDetails(BusinessProfile business) {
    final bankName = (business.bankName?.trim().isNotEmpty ?? false)
        ? business.bankName!.trim()
        : '-';
    final accountHolderName =
        (business.accountHolderName?.trim().isNotEmpty ?? false)
        ? business.accountHolderName!.trim()
        : '-';
    final accountNumber = (business.accountNumber?.trim().isNotEmpty ?? false)
        ? business.accountNumber!.trim()
        : '-';
    final ifscCode = (business.ifscCode?.trim().isNotEmpty ?? false)
        ? business.ifscCode!.trim()
        : '-';

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Padding(
        padding: const pw.EdgeInsets.all(10),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              "Bank Details",
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),

            pw.SizedBox(height: 8),

            pw.Table(
              columnWidths: {
                0: const pw.FixedColumnWidth(110), // Label
                1: const pw.FixedColumnWidth(10), // Colon
                2: const pw.FlexColumnWidth(), // Value
              },
              defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
              children: [
                _buildBankRow("Bank Name", bankName),
                _buildBankRow("Account Holder", accountHolderName),
                _buildBankRow("Account Number", accountNumber),
                _buildBankRow("IFSC Code", ifscCode),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static pw.TableRow _buildBankRow(String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Text(
            label,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        ),

        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Text(
            ":",
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        ),

        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Text(value),
        ),
      ],
    );
  }

  static pw.Widget _buildSignature(
    BusinessProfile business,
    Uint8List signatureBytes,
  ) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Center(
        child: pw.Padding(
          padding: const pw.EdgeInsets.all(10),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                "For ${business.garageName}",
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              ),
              pw.SizedBox(height: 8),
              if (signatureBytes.isNotEmpty)
                pw.Image(
                  pw.MemoryImage(signatureBytes),
                  height: 42,
                  fit: pw.BoxFit.contain,
                )
              else
                pw.SizedBox(height: 42),
              pw.SizedBox(height: 6),
              pw.Text(
                "Authorized Signature",
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // FOOTER
  // =====================================================
  static pw.Widget _buildFooter(Invoice invoice, BusinessProfile business) {
    final isQuotation = BillingDocumentType.isQuotation(invoice.invoiceId);
    return pw.Column(
      children: [
        if (isQuotation)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Text(
              "This is a quotation and not a final tax invoice.",
              style: pw.TextStyle(
                fontSize: 8,
                color: PdfColors.grey700,
                fontStyle: pw.FontStyle.italic,
              ),
            ),
          ),
        pw.Center(
          child: pw.Text(
            "Thank you for choosing ${business.garageName}",
            style: const pw.TextStyle(fontSize: 10),
          ),
        ),
      ],
    );
  }
}
