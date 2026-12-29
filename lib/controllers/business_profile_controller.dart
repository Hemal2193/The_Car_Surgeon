import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tcs/database/hive_boxes.dart';
import 'package:tcs/models/business_profile_model.dart';
import 'package:tcs/models/sync_status.dart';
import 'package:tcs/services/auth_service.dart';
import 'package:tcs/services/invoice_pdf_cache.dart';
import 'package:tcs/services/supabase_sync_service.dart';
import 'package:tcs/utils/platform_utils.dart';
import 'package:window_manager/window_manager.dart';

/// Manages the garage's business profile locally in Hive and synchronizes it
/// with Supabase (`business_profiles` table + `business-assets` storage bucket).
class BusinessProfileController extends GetxController {
  static const String storageBucket = 'business-assets';

  final Box<BusinessProfile> profileBox = Hive.box<BusinessProfile>(
    HiveBoxes.businessProfiles,
  );

  String? _testUserId;

  @visibleForTesting
  void setTestUserId(String? userId) {
    _testUserId = userId;
    update();
  }

  String get currentUserId {
    if (_testUserId != null) return _testUserId!;
    try {
      return AuthService.currentUser?.id ?? '';
    } catch (_) {
      return '';
    }
  }

  BusinessProfile? getProfileForUser(String userId) {
    if (userId.isEmpty) return null;
    return profileBox.get(userId);
  }

  BusinessProfile? get activeProfile => getProfileForUser(currentUserId);

  bool get hasProfile => activeProfile != null;

  bool get isGstRegistered => activeProfile?.isGstRegistered ?? false;

  Future<void> saveProfile(
    BusinessProfile profile, {
    bool triggerSync = true,
  }) async {
    profile.updatedAt = DateTime.now();
    profile.syncStatus = SyncStatus.pending;

    await Zone.root.run(() => profileBox.put(profile.userId, profile));
    pdfCache.clear();
    await syncWindowTitle(profile: profile);
    update();

    if (triggerSync && Get.isRegistered<SupabaseSyncService>()) {
      await Get.find<SupabaseSyncService>().syncBusinessProfile();
    }
  }

  Future<void> markAsSynced(String userId) async {
    final profile = profileBox.get(userId);
    if (profile == null) return;
    profile.syncStatus = SyncStatus.synced;
    await profileBox.put(userId, profile);
    update();
  }

  Future<void> upsertFromRemote(BusinessProfile remoteProfile) async {
    final local = profileBox.get(remoteProfile.userId);
    if (local == null || remoteProfile.updatedAt.isAfter(local.updatedAt)) {
      remoteProfile.localLogoPath ??= local?.localLogoPath;
      remoteProfile.localSignaturePath ??= local?.localSignaturePath;
      remoteProfile.syncStatus = SyncStatus.synced;
      await profileBox.put(remoteProfile.userId, remoteProfile);
      await _cacheProfileAssets(remoteProfile);
      pdfCache.clear();
      await syncWindowTitle(profile: remoteProfile);
      update();
    }
  }

  /// Checks whether the user already has a profile locally or remotely in
  /// Supabase. Caches fetched remote profile & assets locally.
  Future<bool> ensureProfileLoadedForUser(String userId) async {
    if (userId.isEmpty) return false;

    final local = profileBox.get(userId);
    if (local != null) {
      await _cacheProfileAssets(local);
      await syncWindowTitle(profile: local);
      update();
      return true;
    }

    final remote = await fetchFromRemote(userId);
    if (remote != null) {
      return true;
    }

    await syncWindowTitle(profile: null);
    return false;
  }

  Future<BusinessProfile?> fetchFromRemote(String userId) async {
    if (userId.isEmpty) return null;
    try {
      final response = await Supabase.instance.client
          .from('business_profiles')
          .select()
          .eq('user_id', userId)
          .maybeSingle()
          .timeout(const Duration(seconds: 6));

      if (response == null) return null;
      final profile = BusinessProfile.fromSupabase(
        Map<String, dynamic>.from(response),
      );
      await upsertFromRemote(profile);
      return profileBox.get(userId);
    } catch (e) {
      debugPrint('BusinessProfile fetchFromRemote error: $e');
      return profileBox.get(userId);
    }
  }

  /// Downloads and caches remote logo/signature files from Supabase Storage
  /// into local app support storage when URLs/paths are present.
  Future<void> _cacheProfileAssets(BusinessProfile profile) async {
    bool changed = false;

    if (profile.logoUrl != null &&
        profile.logoUrl!.trim().isNotEmpty &&
        (profile.localLogoPath == null ||
            !File(profile.localLogoPath!).existsSync())) {
      final cached = await _downloadAsset(
        userId: profile.userId,
        remotePath: profile.logoUrl!,
        fileName: 'logo.png',
      );
      if (cached != null) {
        profile.localLogoPath = cached;
        changed = true;
      }
    }

    if (profile.signatureUrl != null &&
        profile.signatureUrl!.trim().isNotEmpty &&
        (profile.localSignaturePath == null ||
            !File(profile.localSignaturePath!).existsSync())) {
      final cached = await _downloadAsset(
        userId: profile.userId,
        remotePath: profile.signatureUrl!,
        fileName: 'signature.png',
      );
      if (cached != null) {
        profile.localSignaturePath = cached;
        changed = true;
      }
    }

    if (changed) {
      await Zone.root.run(() => profileBox.put(profile.userId, profile));
    }
  }

  Future<String?> _downloadAsset({
    required String userId,
    required String remotePath,
    required String fileName,
  }) async {
    try {
      final bytes = await Supabase.instance.client.storage
          .from(storageBucket)
          .download(remotePath);
      final supportDir = await getApplicationSupportDirectory();
      final targetDir = Directory(
        '${supportDir.path}${Platform.pathSeparator}business_assets${Platform.pathSeparator}$userId',
      );
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
      final file = File('${targetDir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (e) {
      debugPrint('Asset cache download skipped ($remotePath): $e');
      return null;
    }
  }

  /// Skeleton helper for future logo/signature upload integration with Supabase Storage.
  Future<String?> uploadAssetStub({
    required String userId,
    required File file,
    required String assetName,
  }) async {
    // Logo & signature upload UI/picker wiring will connect here.
    final remotePath = '$userId/$assetName';
    final bytes = await file.readAsBytes();
    await Supabase.instance.client.storage
        .from(storageBucket)
        .uploadBinary(
          remotePath,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );
    return remotePath;
  }

  Future<void> syncWindowTitle({BusinessProfile? profile}) async {
    if (_testUserId != null || !PlatformUtils.isDesktop) return;
    final resolved = profile ?? activeProfile;
    final title = (resolved != null && resolved.garageName.trim().isNotEmpty)
        ? resolved.garageName.trim()
        : 'Garage Management ERP';
    try {
      await windowManager.setTitle(title);
    } catch (_) {
      // Ignored in headless / widget test environments without native windowManager.
    }
  }
}
