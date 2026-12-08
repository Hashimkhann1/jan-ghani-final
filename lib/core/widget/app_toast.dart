import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

import '../color/app_color.dart';
import '../color/branch_color.dart';
import 'responsive.dart';

/// App ke saare chhote messages: upar daayein (phone par upar beech) wala card.
/// Context nahi chahiye — `main` mein `ToastificationWrapper` laga hai.
class AppToast {
  AppToast._();

  /// [onClose] sirf ✕ dabane par chalta hai (jaise provider ka error saaf karna).
  static void success(String message, {VoidCallback? onClose}) => _show(
      ToastificationType.success, 'Success', message,
      color: AppColor.success,
      icon: Icons.check_circle_rounded,
      onClose: onClose);

  static void error(String message, {VoidCallback? onClose}) => _show(
      ToastificationType.error, 'Error', message,
      color: AppColor.error,
      icon: Icons.error_rounded,
      seconds: 5,
      onClose: onClose);

  static void warning(String message) => _show(
      ToastificationType.warning, 'Warning', message,
      color: AppColor.warningDark,
      icon: Icons.warning_amber_rounded,
      seconds: 4);

  /// Ittila, chahe to button ke saath (jaise "View").
  static void info(
    String message, {
    String title = 'Info',
    IconData icon = Icons.info_rounded,
    String? actionLabel,
    VoidCallback? onAction,
    int seconds = 3,
  }) =>
      _show(ToastificationType.info, title, message,
          color: BranchColor.navy,
          icon: icon,
          seconds: seconds,
          actionLabel: actionLabel,
          onAction: onAction);

  static ToastificationItem? _last;
  static String? _lastKey;
  static DateTime _lastAt = DateTime(0);

  static void _show(
    ToastificationType type,
    String title,
    String message, {
    required Color color,
    required IconData icon,
    int seconds = 3,
    VoidCallback? onClose,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    // Wahi message bar bar aaye to dher na bane.
    final key = '$title|$message';
    final now = DateTime.now();
    if (key == _lastKey) {
      // Abhi abhi dikha hai to dobara nahi; warna purana hata kar naya.
      if (now.difference(_lastAt) < const Duration(milliseconds: 1200)) return;
      if (_last != null) {
        toastification.dismiss(_last!, showRemoveAnimation: false);
      }
    }
    _lastKey = key;
    _lastAt  = now;

    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final isPhone =
        view.physicalSize.width / view.devicePixelRatio < kMobileBreakpoint;

    _last = toastification.show(
      type:  type,
      style: ToastificationStyle.flat,
      alignment: isPhone ? Alignment.topCenter : Alignment.topRight,
      autoCloseDuration: Duration(seconds: seconds),
      animationDuration: const Duration(milliseconds: 250),
      title: Text(title,
          style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: BranchColor.navy)),
      description: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: AppColor.textSecondary)),
          if (actionLabel != null)
            TextButton(
              onPressed: () {
                if (_last != null) toastification.dismiss(_last!);
                onAction?.call();
              },
              style: TextButton.styleFrom(
                foregroundColor: BranchColor.navy,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                alignment: Alignment.centerLeft,
              ),
              child: Text(actionLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      icon: Container(
        width:  36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      primaryColor:    color,
      backgroundColor: Colors.white,
      foregroundColor: BranchColor.navy,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: BranchColor.line),
      boxShadow: const [
        BoxShadow(
            color: Color(0x1F0B1B3A), blurRadius: 18, offset: Offset(0, 8)),
      ],
      showProgressBar: true,
      progressBarTheme: ProgressIndicatorThemeData(
        color: color,
        linearTrackColor: color.withValues(alpha: 0.12),
        linearMinHeight: 3,
      ),
      pauseOnHover: true,
      dragToClose: true,
      callbacks: ToastificationCallbacks(
        onCloseButtonTap: (item) {
          toastification.dismiss(item);
          try {
            onClose?.call();
          } catch (_) {
            // Screen band ho chuki ho to ref use nahi ho sakta.
          }
        },
      ),
    );
  }
}
