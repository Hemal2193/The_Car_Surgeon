import 'package:flutter/material.dart';

/// Centralized helper for displaying consistent, keyboard-friendly,
/// swipe-dismissible modal bottom sheets across the application.
class AppBottomSheet {
  AppBottomSheet._();

  /// Opens a modal bottom sheet with consistent animation, safe-area handling,
  /// swipe-to-dismiss, and stacked-sheet focus isolation.
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isDismissible = true,
    bool enableDrag = true,
    bool useRootNavigator = false,
  }) async {
    // Detach any existing focus (e.g. on an underlying form or stacked sheet)
    // before presenting the new bottom sheet.
    FocusManager.instance.primaryFocus?.unfocus();

    final result = await showModalBottomSheet<T>(
      context: context,
      useRootNavigator: useRootNavigator,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      backgroundColor: Colors.transparent,
      elevation: 0,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 240),
        reverseDuration: Duration(milliseconds: 200),
      ),
      builder: builder,
    );

    // Clear any stray focus left by the dismissed sheet without disturbing
    // the underlying sheet's preserved form state or scroll position.
    FocusManager.instance.primaryFocus?.unfocus();
    return result;
  }
}

/// Reusable bottom sheet shell that handles:
/// - rounded white surface & consistent drag handle
/// - real-time keyboard inset adjustment without double-padding or overflow
/// - automatic scroll-into-view for the currently focused field
/// - stacked-sheet route awareness (only the topmost sheet reacts to focus/IME)
/// - optional [onWillDismiss] confirmation callback
class AppBottomSheetContainer extends StatefulWidget {
  final Widget child;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry padding;
  final bool showDragHandle;
  final double maxHeightFactor;
  final Future<bool> Function()? onWillDismiss;

  const AppBottomSheetContainer({
    super.key,
    required this.child,
    this.scrollController,
    this.padding = const EdgeInsets.all(20),
    this.showDragHandle = true,
    this.maxHeightFactor = 0.92,
    this.onWillDismiss,
  });

  @override
  State<AppBottomSheetContainer> createState() =>
      _AppBottomSheetContainerState();
}

class _AppBottomSheetContainerState extends State<AppBottomSheetContainer>
    with WidgetsBindingObserver {
  late final ScrollController _scrollController;
  late final bool _ownsScrollController;

  @override
  void initState() {
    super.initState();
    _ownsScrollController = widget.scrollController == null;
    _scrollController = widget.scrollController ?? ScrollController();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsScrollController) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    _scheduleEnsureFocusedVisible();
  }

  void _handleFocusChange() {
    _scheduleEnsureFocusedVisible();
  }

  bool _isDescendantOfThisSheet(BuildContext target) {
    bool found = false;
    target.visitAncestorElements((element) {
      if (element == context) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  void _scheduleEnsureFocusedVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // Only the topmost bottom sheet should adjust scroll for keyboard/focus.
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;

      final focusCtx = FocusManager.instance.primaryFocus?.context;
      if (focusCtx == null || !focusCtx.mounted) return;
      if (!_isDescendantOfThisSheet(focusCtx)) return;

      Scrollable.ensureVisible(
        focusCtx,
        alignment: 0.35,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardInset = media.viewInsets.bottom;
    final availableAboveKeyboard =
        (media.size.height - media.padding.top - keyboardInset).clamp(
          0.0,
          media.size.height,
        );
    final double maxHeight =
        (availableAboveKeyboard *
                (keyboardInset > 0 ? 0.96 : widget.maxHeightFactor))
            .clamp(0.0, availableAboveKeyboard);

    Widget sheet = Material(
      color: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboardInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: SafeArea(
              top: false,
              bottom: keyboardInset == 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.showDragHandle) ...[
                    const SizedBox(height: 12),
                    Center(
                      child: Container(
                        width: 50,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Flexible(
                    child: MediaQuery.removeViewInsets(
                      removeBottom: true,
                      context: context,
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: widget.padding,
                        child: widget.child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.onWillDismiss != null) {
      sheet = PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          final shouldClose = await widget.onWillDismiss!();
          if (shouldClose && context.mounted) {
            Navigator.of(context).pop(result);
          }
        },
        child: sheet,
      );
    }

    return sheet;
  }
}
