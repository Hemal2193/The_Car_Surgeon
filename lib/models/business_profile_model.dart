import 'package:hive/hive.dart';

import 'sync_status.dart';

part 'business_profile_model.g.dart';

@HiveType(typeId: 10)
class BusinessProfile extends HiveObject {
  @HiveField(0)
  String userId;

  @HiveField(1)
  String garageName;

  @HiveField(2)
  String? tagline;

  @HiveField(3)
  String contactNumber;

  @HiveField(4)
  String? altContactNumber;

  @HiveField(5)
  String? email;

  @HiveField(6)
  String address;

  @HiveField(7)
  bool isGstRegistered;

  @HiveField(8)
  String? gstin;

  @HiveField(9)
  String? panNumber;

  @HiveField(10)
  String? bankName;

  @HiveField(11)
  String? accountHolderName;

  @HiveField(12)
  String? accountNumber;

  @HiveField(13)
  String? ifscCode;

  @HiveField(14)
  String? logoUrl;

  @HiveField(15)
  String? localLogoPath;

  @HiveField(16)
  String? signatureUrl;

  @HiveField(17)
  String? localSignaturePath;

  @HiveField(18)
  DateTime createdAt;

  @HiveField(19)
  DateTime updatedAt;

  @HiveField(20)
  SyncStatus syncStatus;

  BusinessProfile({
    required this.userId,
    required this.garageName,
    this.tagline,
    required this.contactNumber,
    this.altContactNumber,
    this.email,
    required this.address,
    this.isGstRegistered = false,
    this.gstin,
    this.panNumber,
    this.bankName,
    this.accountHolderName,
    this.accountNumber,
    this.ifscCode,
    this.logoUrl,
    this.localLogoPath,
    this.signatureUrl,
    this.localSignaturePath,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  /// Creates an immutable snapshot map stored on newly issued invoices so
  /// later profile edits do not alter previously issued invoices.
  Map<String, dynamic> toSnapshot() {
    return {
      'garage_name': garageName,
      'tagline': tagline,
      'contact_number': contactNumber,
      'alt_contact_number': altContactNumber,
      'email': email,
      'address': address,
      'is_gst_registered': isGstRegistered,
      'gstin': gstin,
      'pan_number': panNumber,
      'bank_name': bankName,
      'account_holder_name': accountHolderName,
      'account_number': accountNumber,
      'ifsc_code': ifscCode,
      'logo_url': logoUrl,
      'signature_url': signatureUrl,
    };
  }

  factory BusinessProfile.fromSnapshot(
    Map<String, dynamic> map, {
    String userId = '',
  }) {
    return BusinessProfile(
      userId: userId,
      garageName: map['garage_name']?.toString() ?? '',
      tagline: map['tagline']?.toString(),
      contactNumber: map['contact_number']?.toString() ?? '',
      altContactNumber: map['alt_contact_number']?.toString(),
      email: map['email']?.toString(),
      address: map['address']?.toString() ?? '',
      isGstRegistered: map['is_gst_registered'] == true,
      gstin: map['gstin']?.toString(),
      panNumber: map['pan_number']?.toString(),
      bankName: map['bank_name']?.toString(),
      accountHolderName: map['account_holder_name']?.toString(),
      accountNumber: map['account_number']?.toString(),
      ifscCode: map['ifsc_code']?.toString(),
      logoUrl: map['logo_url']?.toString(),
      signatureUrl: map['signature_url']?.toString(),
      syncStatus: SyncStatus.synced,
    );
  }

  factory BusinessProfile.fromSupabase(Map<String, dynamic> map) {
    return BusinessProfile(
      userId: map['user_id']?.toString() ?? '',
      garageName: map['garage_name']?.toString() ?? '',
      tagline: map['tagline']?.toString(),
      contactNumber: map['contact_number']?.toString() ?? '',
      altContactNumber: map['alt_contact_number']?.toString(),
      email: map['email']?.toString(),
      address: map['address']?.toString() ?? '',
      isGstRegistered: map['is_gst_registered'] == true,
      gstin: map['gstin']?.toString(),
      panNumber: map['pan_number']?.toString(),
      bankName: map['bank_name']?.toString(),
      accountHolderName: map['account_holder_name']?.toString(),
      accountNumber: map['account_number']?.toString(),
      ifscCode: map['ifsc_code']?.toString(),
      logoUrl: map['logo_url']?.toString(),
      signatureUrl: map['signature_url']?.toString(),
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'].toString())
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'].toString())
          : DateTime.now(),
      syncStatus: SyncStatus.synced,
    );
  }

  Map<String, dynamic> toSupabaseMap() {
    return {
      'user_id': userId,
      'garage_name': garageName,
      'tagline': tagline,
      'contact_number': contactNumber,
      'alt_contact_number': altContactNumber,
      'email': email,
      'address': address,
      'is_gst_registered': isGstRegistered,
      'gstin': gstin,
      'pan_number': panNumber,
      'bank_name': bankName,
      'account_holder_name': accountHolderName,
      'account_number': accountNumber,
      'ifsc_code': ifscCode,
      'logo_url': logoUrl,
      'signature_url': signatureUrl,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  bool get hasBankDetails =>
      (bankName?.trim().isNotEmpty ?? false) ||
      (accountHolderName?.trim().isNotEmpty ?? false) ||
      (accountNumber?.trim().isNotEmpty ?? false) ||
      (ifscCode?.trim().isNotEmpty ?? false);

  String get initials {
    final words = garageName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'G';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return (words[0][0] + words[1][0]).toUpperCase();
  }
}
