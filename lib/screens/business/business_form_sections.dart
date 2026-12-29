import 'dart:io';

import 'package:flutter/material.dart';
import 'package:tcs/widgets/app_text_field.dart';

/// Shared validators for Business Setup and Settings forms.
class BusinessFormValidators {
  BusinessFormValidators._();

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _gstinRegex = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$',
  );

  static String? validateGarageName(String value) {
    if (value.trim().isEmpty) return 'Garage name is required';
    return null;
  }

  static String? validateContactNumber(
    String value, {
    required bool isRequired,
  }) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return isRequired ? 'Contact number is required' : null;
    }
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7 || digits.length > 15) {
      return 'Enter a valid contact number';
    }
    return null;
  }

  static String? validateEmail(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? validateAddress(String value) {
    if (value.trim().isEmpty) return 'Business address is required';
    return null;
  }

  static String? validateGstin(String value, {required bool isGstRegistered}) {
    if (!isGstRegistered) return null;
    final trimmed = value.trim().toUpperCase();
    if (trimmed.isEmpty) return 'GSTIN is required for GST registered businesses';
    if (!_gstinRegex.hasMatch(trimmed)) {
      return 'Enter a valid 15-character GSTIN';
    }
    return null;
  }
}

/// Skeleton upload tile for garage logo and authorized signature images.
class BusinessAssetUploadSkeleton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String? localPath;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  const BusinessAssetUploadSkeleton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.localPath,
    this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hasFile =
        localPath != null &&
        localPath!.isNotEmpty &&
        File(localPath!).existsSync();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: hasFile
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Image.file(File(localPath!), fit: BoxFit.cover),
                    )
                  : Icon(icon, color: Colors.black54, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasFile ? 'Image cached locally' : subtitle,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            if (hasFile && onClear != null)
              IconButton(
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Remove',
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Upload',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class BusinessDetailsFields extends StatelessWidget {
  final TextEditingController garageNameController;
  final TextEditingController taglineController;
  final TextEditingController contactController;
  final TextEditingController altContactController;
  final TextEditingController emailController;
  final TextEditingController addressController;
  final String? localLogoPath;
  final VoidCallback? onLogoTap;
  final VoidCallback? onLogoClear;
  final String? garageNameError;
  final String? contactError;
  final String? altContactError;
  final String? emailError;
  final String? addressError;

  const BusinessDetailsFields({
    super.key,
    required this.garageNameController,
    required this.taglineController,
    required this.contactController,
    required this.altContactController,
    required this.emailController,
    required this.addressController,
    this.localLogoPath,
    this.onLogoTap,
    this.onLogoClear,
    this.garageNameError,
    this.contactError,
    this.altContactError,
    this.emailError,
    this.addressError,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Garage Logo (Optional)'),
        const SizedBox(height: 6),
        BusinessAssetUploadSkeleton(
          title: 'Garage Logo',
          subtitle: 'Optional • Logo upload coming soon',
          icon: Icons.storefront_outlined,
          localPath: localLogoPath,
          onTap: onLogoTap,
          onClear: onLogoClear,
        ),
        const SizedBox(height: 14),

        _fieldLabel('Garage Name *'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'e.g. Apex Auto Care',
          controller: garageNameController,
        ),
        if (garageNameError != null) _errorText(garageNameError!),
        const SizedBox(height: 14),

        _fieldLabel('Business Tagline (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'e.g. A Multibrand Car & Bike Workshop',
          controller: taglineController,
        ),
        const SizedBox(height: 14),

        _fieldLabel('Contact Number *'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'Primary phone number',
          controller: contactController,
          keyboardType: TextInputType.phone,
        ),
        if (contactError != null) _errorText(contactError!),
        const SizedBox(height: 14),

        _fieldLabel('Alternate Contact Number (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'Secondary phone number',
          controller: altContactController,
          keyboardType: TextInputType.phone,
        ),
        if (altContactError != null) _errorText(altContactError!),
        const SizedBox(height: 14),

        _fieldLabel('Email Address (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'workshop@example.com',
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
        ),
        if (emailError != null) _errorText(emailError!),
        const SizedBox(height: 14),

        _fieldLabel('Complete Business Address *'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'Street, city, state, PIN code',
          controller: addressController,
          maxLines: 3,
        ),
        if (addressError != null) _errorText(addressError!),
      ],
    );
  }
}

class TaxDetailsFields extends StatelessWidget {
  final bool isGstRegistered;
  final ValueChanged<bool> onGstChanged;
  final TextEditingController gstinController;
  final TextEditingController panController;
  final String? gstinError;

  const TaxDetailsFields({
    super.key,
    required this.isGstRegistered,
    required this.onGstChanged,
    required this.gstinController,
    required this.panController,
    this.gstinError,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            title: const Text(
              'GST Registered Business',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              isGstRegistered
                  ? 'Invoices will include GSTIN and GST tax breakdown'
                  : 'Non-GST mode: new invoices will not charge GST',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            value: isGstRegistered,
            activeTrackColor: Colors.black,
            activeThumbColor: Colors.white,
            onChanged: onGstChanged,
          ),
        ),
        const SizedBox(height: 14),

        if (isGstRegistered) ...[
          _fieldLabel('GSTIN *'),
          const SizedBox(height: 6),
          AppTextField(
            hintText: '15-character GSTIN (e.g. 24ABCDE1234F1Z5)',
            controller: gstinController,
          ),
          if (gstinError != null) _errorText(gstinError!),
          const SizedBox(height: 14),
        ],

        _fieldLabel('PAN Number (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'e.g. ABCDE1234F',
          controller: panController,
        ),
      ],
    );
  }
}

class BankSignatureFields extends StatelessWidget {
  final TextEditingController bankNameController;
  final TextEditingController accountHolderController;
  final TextEditingController accountNumberController;
  final TextEditingController ifscController;
  final String? localSignaturePath;
  final VoidCallback? onSignatureTap;
  final VoidCallback? onSignatureClear;

  const BankSignatureFields({
    super.key,
    required this.bankNameController,
    required this.accountHolderController,
    required this.accountNumberController,
    required this.ifscController,
    this.localSignaturePath,
    this.onSignatureTap,
    this.onSignatureClear,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Bank Name (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'e.g. State Bank of India',
          controller: bankNameController,
        ),
        const SizedBox(height: 14),

        _fieldLabel('Account Holder Name (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'Account holder or business name',
          controller: accountHolderController,
        ),
        const SizedBox(height: 14),

        _fieldLabel('Account Number (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'Bank account number',
          controller: accountNumberController,
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 14),

        _fieldLabel('IFSC Code (Optional)'),
        const SizedBox(height: 6),
        AppTextField(
          hintText: 'e.g. SBIN0001234',
          controller: ifscController,
        ),
        const SizedBox(height: 14),

        _fieldLabel('Authorized Signature (Optional)'),
        const SizedBox(height: 6),
        BusinessAssetUploadSkeleton(
          title: 'Authorized Signature Image',
          subtitle: 'Optional • Signature upload coming soon',
          icon: Icons.draw_outlined,
          localPath: localSignaturePath,
          onTap: onSignatureTap,
          onClear: onSignatureClear,
        ),
      ],
    );
  }
}

Widget _fieldLabel(String text) {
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
