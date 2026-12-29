import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tcs/controllers/business_profile_controller.dart';
import 'package:tcs/models/business_profile_model.dart';
import 'package:tcs/routes/app_routes.dart';
import 'package:tcs/screens/business/business_form_sections.dart';
import 'package:tcs/services/auth_service.dart';
import 'package:tcs/services/supabase_sync_service.dart';
import 'package:tcs/utils/responsive.dart';
import 'package:tcs/widgets/custom_button.dart';
import 'package:tcs/widgets/logout_confirmation_dialog.dart';
import 'package:tcs/widgets/my_snackbar.dart';

/// Settings page with Business Profile editing and account/sync actions.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _garageNameController = TextEditingController();
  final _taglineController = TextEditingController();
  final _contactController = TextEditingController();
  final _altContactController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();

  bool _isGstRegistered = false;
  final _gstinController = TextEditingController();
  final _panController = TextEditingController();

  final _bankNameController = TextEditingController();
  final _accountHolderController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _ifscController = TextEditingController();

  String? _localLogoPath;
  String? _localSignaturePath;
  String? _logoUrl;
  String? _signatureUrl;
  DateTime? _createdAt;

  String? _garageNameError;
  String? _contactError;
  String? _altContactError;
  String? _emailError;
  String? _addressError;
  String? _gstinError;
  bool _isSaving = false;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _loadProfileIntoForm();
  }

  void _loadProfileIntoForm() {
    final profile = Get.find<BusinessProfileController>().activeProfile;
    if (profile == null) return;
    _garageNameController.text = profile.garageName;
    _taglineController.text = profile.tagline ?? '';
    _contactController.text = profile.contactNumber;
    _altContactController.text = profile.altContactNumber ?? '';
    _emailController.text = profile.email ?? '';
    _addressController.text = profile.address;
    _isGstRegistered = profile.isGstRegistered;
    _gstinController.text = profile.gstin ?? '';
    _panController.text = profile.panNumber ?? '';
    _bankNameController.text = profile.bankName ?? '';
    _accountHolderController.text = profile.accountHolderName ?? '';
    _accountNumberController.text = profile.accountNumber ?? '';
    _ifscController.text = profile.ifscCode ?? '';
    _localLogoPath = profile.localLogoPath;
    _localSignaturePath = profile.localSignaturePath;
    _logoUrl = profile.logoUrl;
    _signatureUrl = profile.signatureUrl;
    _createdAt = profile.createdAt;
  }

  @override
  void dispose() {
    _garageNameController.dispose();
    _taglineController.dispose();
    _contactController.dispose();
    _altContactController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _gstinController.dispose();
    _panController.dispose();
    _bankNameController.dispose();
    _accountHolderController.dispose();
    _accountNumberController.dispose();
    _ifscController.dispose();
    super.dispose();
  }

  String? _nullIfEmpty(TextEditingController c, {bool uppercase = false}) {
    final trimmed = c.text.trim();
    if (trimmed.isEmpty) return null;
    return uppercase ? trimmed.toUpperCase() : trimmed;
  }

  Future<void> _saveChanges() async {
    if (_isSaving) return;

    setState(() {
      _garageNameError = BusinessFormValidators.validateGarageName(
        _garageNameController.text,
      );
      _contactError = BusinessFormValidators.validateContactNumber(
        _contactController.text,
        isRequired: true,
      );
      _altContactError = BusinessFormValidators.validateContactNumber(
        _altContactController.text,
        isRequired: false,
      );
      _emailError = BusinessFormValidators.validateEmail(_emailController.text);
      _addressError = BusinessFormValidators.validateAddress(
        _addressController.text,
      );
      _gstinError = BusinessFormValidators.validateGstin(
        _gstinController.text,
        isGstRegistered: _isGstRegistered,
      );
    });

    if (_garageNameError != null ||
        _contactError != null ||
        _altContactError != null ||
        _emailError != null ||
        _addressError != null ||
        _gstinError != null) {
      return;
    }

    final controller = Get.find<BusinessProfileController>();
    final userId = controller.currentUserId;
    if (userId.isEmpty) return;

    setState(() => _isSaving = true);
    try {
      final updated = BusinessProfile(
        userId: userId,
        garageName: _garageNameController.text.trim(),
        tagline: _nullIfEmpty(_taglineController),
        contactNumber: _contactController.text.trim(),
        altContactNumber: _nullIfEmpty(_altContactController),
        email: _nullIfEmpty(_emailController),
        address: _addressController.text.trim(),
        isGstRegistered: _isGstRegistered,
        gstin: _isGstRegistered
            ? _nullIfEmpty(_gstinController, uppercase: true)
            : null,
        panNumber: _nullIfEmpty(_panController, uppercase: true),
        bankName: _nullIfEmpty(_bankNameController),
        accountHolderName: _nullIfEmpty(_accountHolderController),
        accountNumber: _nullIfEmpty(_accountNumberController),
        ifscCode: _nullIfEmpty(_ifscController, uppercase: true),
        logoUrl: _logoUrl,
        localLogoPath: _localLogoPath,
        signatureUrl: _signatureUrl,
        localSignaturePath: _localSignaturePath,
        createdAt: _createdAt,
      );
      await controller.saveProfile(updated);
      if (mounted) {
        MySnackbar.show(
          title: 'Settings Saved',
          message: 'Business profile updated successfully.',
          type: SnackbarType.success,
          context: context,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _syncNow() async {
    if (_isSyncing || !Get.isRegistered<SupabaseSyncService>()) return;
    setState(() => _isSyncing = true);
    try {
      await Get.find<SupabaseSyncService>().syncAll();
      if (mounted) {
        _loadProfileIntoForm();
        MySnackbar.show(
          title: 'Sync Complete',
          message: 'All data synchronized with Supabase.',
          type: SnackbarType.success,
          context: context,
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _showUploadSkeletonNotice(String label) {
    MySnackbar.show(
      title: label,
      message: 'Image upload will be connected in a future update.',
      type: SnackbarType.info,
      context: context,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);

    if (isDesktop) {
      return ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      cButton(
                        _saveChanges,
                        _isSaving ? 'Saving...' : 'Save Changes',
                        true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildContent(isDesktop: true),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Settings',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildContent(isDesktop: false),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: cButton(
                  _saveChanges,
                  _isSaving ? 'Saving...' : 'Save Changes',
                  true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent({required bool isDesktop}) {
    String? accountEmail;
    try {
      accountEmail = AuthService.currentUser?.email;
    } catch (_) {}

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionCard(
          title: 'Business Profile',
          subtitle: 'Update your workshop identity, contact details, and branding.',
          child: BusinessDetailsFields(
            garageNameController: _garageNameController,
            taglineController: _taglineController,
            contactController: _contactController,
            altContactController: _altContactController,
            emailController: _emailController,
            addressController: _addressController,
            localLogoPath: _localLogoPath,
            onLogoTap: () => _showUploadSkeletonNotice('Garage Logo Upload'),
            onLogoClear: () => setState(() {
              _localLogoPath = null;
              _logoUrl = null;
            }),
            garageNameError: _garageNameError,
            contactError: _contactError,
            altContactError: _altContactError,
            emailError: _emailError,
            addressError: _addressError,
          ),
        ),
        const SizedBox(height: 16),

        _sectionCard(
          title: 'Tax Details',
          subtitle:
              'Applies to newly created invoices. Existing invoices keep their original tax details.',
          child: TaxDetailsFields(
            isGstRegistered: _isGstRegistered,
            onGstChanged: (value) {
              setState(() {
                _isGstRegistered = value;
                if (!value) _gstinError = null;
              });
            },
            gstinController: _gstinController,
            panController: _panController,
            gstinError: _gstinError,
          ),
        ),
        const SizedBox(height: 16),

        _sectionCard(
          title: 'Bank Details & Signature',
          subtitle: 'Shown on generated invoices and quotations.',
          child: BankSignatureFields(
            bankNameController: _bankNameController,
            accountHolderController: _accountHolderController,
            accountNumberController: _accountNumberController,
            ifscController: _ifscController,
            localSignaturePath: _localSignaturePath,
            onSignatureTap: () => _showUploadSkeletonNotice('Signature Upload'),
            onSignatureClear: () => setState(() {
              _localSignaturePath = null;
              _signatureUrl = null;
            }),
          ),
        ),
        const SizedBox(height: 16),

        _sectionCard(
          title: 'Account & Synchronization',
          subtitle: accountEmail ?? 'Manage synchronization and session.',
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _syncNow,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black,
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                icon: const Icon(Icons.sync, size: 16),
                label: Text(_isSyncing ? 'Syncing...' : 'Sync Now'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () {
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
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade200),
                ),
                icon: const Icon(Icons.logout, size: 16),
                label: const Text('Logout'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
