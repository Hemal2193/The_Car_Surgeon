import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tcs/controllers/business_profile_controller.dart';
import 'package:tcs/routes/app_routes.dart';
import 'package:tcs/services/auth_service.dart';
import 'package:tcs/utils/app_pages.dart';
import 'package:tcs/widgets/logout_confirmation_dialog.dart';

class AppSidebar extends StatelessWidget {
  final AppPage currentPage;
  final Function(AppPage) onPageSelected;

  const AppSidebar({
    super.key,
    required this.currentPage,
    required this.onPageSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      color: Colors.black,
      child: Column(
        children: [
          const SizedBox(height: 14),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: GetBuilder<BusinessProfileController>(
              builder: (businessCtrl) {
                final profile = businessCtrl.activeProfile;
                final logoPath = profile?.localLogoPath;
                final hasLogo =
                    logoPath != null &&
                    logoPath.isNotEmpty &&
                    File(logoPath).existsSync();
                final displayName =
                    (profile != null && profile.garageName.trim().isNotEmpty)
                    ? profile.garageName.trim().toUpperCase()
                    : 'GARAGE ERP';

                return Column(
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: Colors.white12,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: hasLogo
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(11),
                              child: Image.file(
                                File(logoPath),
                                width: 96,
                                height: 96,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Center(
                              child: Text(
                                profile?.initials ?? 'G',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      displayName,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 20),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildMenuItem(
                    title: 'Dashboard',
                    icon: Icons.dashboard_outlined,
                    page: AppPage.dashboard,
                  ),
                  _buildMenuItem(
                    title: 'Customers',
                    icon: Icons.people_outline,
                    page: AppPage.customers,
                  ),
                  _buildMenuItem(
                    title: 'Vehicles',
                    icon: Icons.directions_car_outlined,
                    page: AppPage.vehicles,
                  ),
                  _buildMenuItem(
                    title: 'Billing',
                    icon: Icons.receipt_long_outlined,
                    page: AppPage.invoices,
                  ),
                  _buildMenuItem(
                    title: 'Payments',
                    icon: Icons.payments_outlined,
                    page: AppPage.payments,
                  ),
                  _buildMenuItem(
                    title: 'Items',
                    icon: Icons.inventory_2_outlined,
                    page: AppPage.items,
                  ),
                  _buildMenuItem(
                    title: 'Reminders',
                    icon: Icons.notifications_outlined,
                    page: AppPage.reminders,
                  ),
                  _buildMenuItem(
                    title: 'Settings',
                    icon: Icons.settings_outlined,
                    page: AppPage.settings,
                  ),
                ],
              ),
            ),
          ),

          const Divider(color: Colors.white24, height: 1, thickness: 1),

          _buildLogoutButton(context),
        ],
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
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
      child: Container(
        height: 40,
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 15),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          children: [
            Icon(Icons.logout, color: Colors.white70),
            SizedBox(width: 12),
            Text(
              'Logout',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required String title,
    required IconData icon,
    required AppPage page,
  }) {
    bool isSelected = currentPage == page;

    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: () {
        onPageSelected(page);
      },
      child: Container(
        height: 50,
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 15),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? Colors.black : Colors.white),

            const SizedBox(width: 12),

            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
