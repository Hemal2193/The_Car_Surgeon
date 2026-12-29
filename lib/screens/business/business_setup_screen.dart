import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tcs/controllers/business_profile_controller.dart';
import 'package:tcs/models/business_profile_model.dart';
import 'package:tcs/routes/app_routes.dart';
import 'package:tcs/screens/business/business_form_sections.dart';
import 'package:tcs/services/auth_service.dart';
import 'package:tcs/utils/responsive.dart';
import 'package:tcs/widgets/app_titlebar.dart';
import 'package:tcs/widgets/custom_button.dart';
import 'package:tcs/widgets/logout_confirmation_dialog.dart';
import 'package:tcs/widgets/my_snackbar.dart';

/// Three-step onboarding flow to configure the garage's business profile
/// after first-time authentication when no profile exists yet.
class BusinessSetupScreen extends StatefulWidget {
  const BusinessSetupScreen({super.key});

  @override
  State<BusinessSetupScreen> createState() => _BusinessSetupScreenState();
}

class _BusinessSetupScreenState extends State<BusinessSetupScreen> {
  int _currentStep = 0;
  bool _isSaving = false;

  // Step 1 — Business Details
  final _garageNameController = TextEditingController();
  final _taglineController = TextEditingController();
  final _contactController = TextEditingController();
  final _altContactController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  String? _localLogoPath;

  // Step 2 — Tax Details
  bool _isGstRegistered = false;
  final _gstinController = TextEditingController();
  final _panController = TextEditingController();

  // Step 3 — Bank Details & Signature
  final _bankNameController = TextEditingController();
  final _accountHolderController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _ifscController = TextEditingController();
  String? _localSignaturePath;

  // Validation errors
  String? _garageNameError;
  String? _contactError;
  String? _altContactError;
  String? _emailError;
  String? _addressError;
  String? _gstinError;

  @override
  void initState() {
    super.initState();
    final controller = Get.find<BusinessProfileController>();
    final existing = controller.activeProfile;
    if (existing != null) {
      _garageNameController.text = existing.garageName;
      _taglineController.text = existing.tagline ?? '';
      _contactController.text = existing.contactNumber;
      _altContactController.text = existing.altContactNumber ?? '';
      _emailController.text = existing.email ?? '';
      _addressController.text = existing.address;
      _localLogoPath = existing.localLogoPath;
      _isGstRegistered = existing.isGstRegistered;
      _gstinController.text = existing.gstin ?? '';
      _panController.text = existing.panNumber ?? '';
      _bankNameController.text = existing.bankName ?? '';
      _accountHolderController.text = existing.accountHolderName ?? '';
      _accountNumberController.text = existing.accountNumber ?? '';
      _ifscController.text = existing.ifscCode ?? '';
      _localSignaturePath = existing.localSignaturePath;
    } else {
      try {
        final userEmail = AuthService.currentUser?.email;
        if (userEmail != null && userEmail.isNotEmpty) {
          _emailController.text = userEmail;
        }
      } catch (_) {}
    }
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

  bool _validateStep1() {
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
    });
    return _garageNameError == null &&
        _contactError == null &&
        _altContactError == null &&
        _emailError == null &&
        _addressError == null;
  }

  bool _validateStep2() {
    setState(() {
      _gstinError = BusinessFormValidators.validateGstin(
        _gstinController.text,
        isGstRegistered: _isGstRegistered,
      );
    });
    return _gstinError == null;
  }

  void _onContinue() {
    if (_currentStep == 0) {
      if (!_validateStep1()) return;
      setState(() => _currentStep = 1);
      return;
    }
    if (_currentStep == 1) {
      if (!_validateStep2()) return;
      setState(() => _currentStep = 2);
      return;
    }
    _completeSetup(skipBankStep: false);
  }

  void _onBack() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  String? _nullIfEmpty(TextEditingController c, {bool uppercase = false}) {
    final trimmed = c.text.trim();
    if (trimmed.isEmpty) return null;
    return uppercase ? trimmed.toUpperCase() : trimmed;
  }

  Future<void> _completeSetup({required bool skipBankStep}) async {
    if (_isSaving) return;
    if (!_validateStep1()) {
      setState(() => _currentStep = 0);
      return;
    }
    if (!_validateStep2()) {
      setState(() => _currentStep = 1);
      return;
    }

    final controller = Get.find<BusinessProfileController>();
    final userId = controller.currentUserId;
    if (userId.isEmpty) {
      MySnackbar.show(
        title: 'Session Error',
        message: 'Please log in again to save your business profile.',
        type: SnackbarType.error,
        context: context,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final profile = BusinessProfile(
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
        bankName: skipBankStep ? null : _nullIfEmpty(_bankNameController),
        accountHolderName: skipBankStep
            ? null
            : _nullIfEmpty(_accountHolderController),
        accountNumber: skipBankStep
            ? null
            : _nullIfEmpty(_accountNumberController),
        ifscCode: skipBankStep
            ? null
            : _nullIfEmpty(_ifscController, uppercase: true),
        localLogoPath: _localLogoPath,
        localSignaturePath: skipBankStep ? null : _localSignaturePath,
      );

      await controller.saveProfile(profile);
      if (!mounted) return;
      AppRoutes.offAll(AppRoutes.home);
    } finally {
      if (mounted) setState(() => _isSaving = false);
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

    return Scaffold(
      backgroundColor: Colors.white,
      body: isDesktop
          ? Column(
              children: [
                const AppTitleBar(),
                Expanded(
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(
                      context,
                    ).copyWith(scrollbars: false),
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 24,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 620),
                          child: Container(
                            padding: const EdgeInsets.all(28),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: _buildBody(isDesktop: true),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : SafeArea(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                child: _buildBody(isDesktop: false),
              ),
            ),
    );
  }

  Widget _buildBody({required bool isDesktop}) {
    const stepTitles = [
      'Business Details',
      'Tax Details',
      'Bank Details & Signature',
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Business Setup',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Configure your garage details to personalize invoices and workspace.',
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Logout',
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
              icon: const Icon(Icons.logout, size: 20, color: Colors.black54),
            ),
          ],
        ),
        const SizedBox(height: 20),

        _buildStepIndicator(stepTitles),
        const SizedBox(height: 20),
        Divider(height: 1, color: Colors.grey.shade200),
        const SizedBox(height: 20),

        Text(
          'Step ${_currentStep + 1} of 3 — ${stepTitles[_currentStep]}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),

        if (_currentStep == 0)
          BusinessDetailsFields(
            garageNameController: _garageNameController,
            taglineController: _taglineController,
            contactController: _contactController,
            altContactController: _altContactController,
            emailController: _emailController,
            addressController: _addressController,
            localLogoPath: _localLogoPath,
            onLogoTap: () => _showUploadSkeletonNotice('Garage Logo Upload'),
            onLogoClear: () => setState(() => _localLogoPath = null),
            garageNameError: _garageNameError,
            contactError: _contactError,
            altContactError: _altContactError,
            emailError: _emailError,
            addressError: _addressError,
          )
        else if (_currentStep == 1)
          TaxDetailsFields(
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
          )
        else
          BankSignatureFields(
            bankNameController: _bankNameController,
            accountHolderController: _accountHolderController,
            accountNumberController: _accountNumberController,
            ifscController: _ifscController,
            localSignaturePath: _localSignaturePath,
            onSignatureTap: () =>
                _showUploadSkeletonNotice('Signature Upload'),
            onSignatureClear: () => setState(() => _localSignaturePath = null),
          ),

        const SizedBox(height: 24),
        _buildFooterButtons(isDesktop: isDesktop),
      ],
    );
  }

  Widget _buildStepIndicator(List<String> titles) {
    return Row(
      children: List.generate(titles.length, (index) {
        final isActive = index == _currentStep;
        final isDone = index < _currentStep;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index < titles.length - 1 ? 8 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: (isActive || isDone)
                        ? Colors.black
                        : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${index + 1}. ${titles[index]}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: (isActive || isDone)
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: (isActive || isDone)
                        ? Colors.black
                        : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildFooterButtons({required bool isDesktop}) {
    final continueLabel = _currentStep == 2
        ? (_isSaving ? 'Saving...' : 'Complete Setup')
        : 'Continue';

    if (!isDesktop && _currentStep == 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          cButton(_onContinue, continueLabel, true),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: cButton(_onBack, 'Back', false)),
              const SizedBox(width: 10),
              Expanded(
                child: cButton(
                  () => _completeSetup(skipBankStep: true),
                  'Skip',
                  false,
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        if (_currentStep > 0) ...[
          cButton(_onBack, 'Back', false),
          const SizedBox(width: 10),
        ],
        const Spacer(),
        if (_currentStep == 2) ...[
          cButton(
            () => _completeSetup(skipBankStep: true),
            'Skip',
            false,
          ),
          const SizedBox(width: 10),
        ],
        cButton(_onContinue, continueLabel, true),
      ],
    );
  }
}
