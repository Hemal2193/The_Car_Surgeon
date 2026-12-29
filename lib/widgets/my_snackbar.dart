import 'package:flutter/material.dart';
import 'package:tcs/main.dart';

enum SnackbarType { normal, success, error, info }

class MySnackbar {
  static const double _desktopBreakpoint = 600;
  static const double _desktopWidth = 340;

  static void show({
    required String message,
    String? title,
    SnackbarType type = SnackbarType.normal,
    IconData? icon,
    bool showIcon = true,
    BuildContext? context,
    Duration duration = const Duration(seconds: 4),
  }) {
    final BuildContext? local = context != null && context.mounted
        ? context
        : null;

    final messenger = local != null
        ? ScaffoldMessenger.of(local)
        : snackbarKey.currentState;
    if (messenger == null) return;

    // Falls back to the messenger's own context, so desktop sizing
    // works even when no context is passed.
    final screenWidth = MediaQuery.sizeOf(local ?? messenger.context).width;
    final isDesktop = screenWidth > _desktopBreakpoint;

    final IconData finalIcon =
        icon ??
        switch (type) {
          SnackbarType.success => Icons.check_rounded,
          SnackbarType.error => Icons.priority_high_rounded,
          SnackbarType.info => Icons.info_outline_rounded,
          SnackbarType.normal => Icons.notifications_none_rounded,
        };

    final snackBar = SnackBar(
      // The card is drawn in the content, so the SnackBar itself is invisible.
      backgroundColor: Colors.transparent,
      elevation: 0,
      padding: EdgeInsets.zero,
      clipBehavior: Clip.none,
      behavior: SnackBarBehavior.floating,
      duration: duration,
      dismissDirection: DismissDirection.horizontal,
      // Desktop: bottom right. Mobile: full width with side gaps.
      margin: isDesktop
          ? EdgeInsets.only(
              left: screenWidth - _desktopWidth - 20,
              right: 20,
              bottom: 20,
            )
          : const EdgeInsets.fromLTRB(16, 0, 16, 16),
      // Builder reads the app theme from where the snackbar is displayed.
      content: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final Color ink = isDark ? Colors.white : Colors.black;
          final Color paper = isDark ? Colors.black : Colors.white;

          // Errors are inverted so they stand out without using colour.
          final isError = type == SnackbarType.error;
          final background = isError ? ink : paper;
          final foreground = isError ? paper : ink;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ink, width: 1.5),
            ),
            child: Row(
              children: [
                if (showIcon) ...[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: foreground,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(finalIcon, color: background, size: 18),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null) ...[
                        Text(
                          title,
                          style: TextStyle(
                            color: foreground,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        message,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 13,
                          fontWeight: title != null
                              ? FontWeight.w400
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    messenger
      ..clearSnackBars()
      ..showSnackBar(snackBar);
  }
}
