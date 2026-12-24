// lib/features/auth/presentation/ytm_online_recovery_banner.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_radii.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/errors/ytm_error_classifier.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../settings/cubit/settings_cubit.dart';
import 'ytm_oauth_login_sheet.dart';
import 'ytm_web_login_sheet.dart';

/// Reusable inline recovery card for Search, Explore, Artist/Album, and Player
/// surfaces whenever YouTube Music fails due to bot protection, geo-blocking,
/// IP blocks, sign-in requirements, offline-only mode, or Wi-Fi-only mode.
class YtmOnlineRecoveryBanner extends StatelessWidget {
  const YtmOnlineRecoveryBanner({
    super.key,
    this.signal,
    this.errorCode,
    this.message,
    this.onRetry,
    this.compact = false,
  });

  final YtmBlockSignal? signal;
  final String? errorCode;
  final String? message;
  final VoidCallback? onRetry;
  final bool compact;

  bool get _isOfflineOnly => errorCode == 'OFFLINE_ONLY';
  bool get _isWifiOnly => errorCode == 'WIFI_ONLY';

  bool get _needsAuth =>
      signal == YtmBlockSignal.botChallenge ||
      signal == YtmBlockSignal.poTokenInvalid ||
      signal == YtmBlockSignal.signInRequired ||
      signal == YtmBlockSignal.ageRestricted;

  bool get _needsProxy =>
      signal == YtmBlockSignal.geoBlocked ||
      signal == YtmBlockSignal.ipBlocked ||
      signal == YtmBlockSignal.rateLimited;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    final (IconData icon, String title, String subtitle) = _resolveCopy(isAr);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? AppSpacing.sm : AppSpacing.md),
      decoration: BoxDecoration(
        color: p.surfaceContainerHigh,
        borderRadius: AppRadii.r16All,
        border: Border.all(color: p.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: p.accent),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: AppFontSize.body,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message != null && message!.trim().isNotEmpty
                          ? message!
                          : subtitle,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: AppFontSize.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (_isOfflineOnly) ...[
                FilledButton.icon(
                  onPressed: () async {
                    await context
                        .read<SettingsCubit?>()
                        ?.setOfflineOnlyMode(false);
                    if (context.mounted) onRetry?.call();
                  },
                  icon: const Icon(Icons.cloud_done_rounded, size: 16),
                  label: Text(isAr ? 'إيقاف وضع الأوفلاين' : 'Go Online'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/downloads'),
                  icon: const Icon(Icons.download_done_rounded, size: 16),
                  label: Text(isAr ? 'التحميلات' : 'Downloads'),
                ),
              ] else if (_isWifiOnly) ...[
                FilledButton.icon(
                  onPressed: () async {
                    await context
                        .read<SettingsCubit?>()
                        ?.setWifiOnlyMode(false);
                    if (context.mounted) onRetry?.call();
                  },
                  icon: const Icon(Icons.signal_cellular_alt_rounded, size: 16),
                  label: Text(
                    isAr ? 'السماح ببيانات الهاتف' : 'Allow Mobile Data',
                  ),
                ),
              ] else ...[
                if (_needsAuth)
                  FilledButton.icon(
                    onPressed: () async {
                      final ok = await YtmLoginMethodPickerSheet.show(context);
                      if (ok == true && context.mounted) {
                        onRetry?.call();
                      }
                    },
                    icon: const Icon(Icons.login_rounded, size: 16),
                    label: Text(
                      isAr ? 'تسجيل دخول Google' : 'Sign in with Google',
                    ),
                  ),
                if (_needsProxy || _needsAuth)
                  OutlinedButton.icon(
                    onPressed: () => context.push('/proxy-settings'),
                    icon: const Icon(Icons.vpn_lock_rounded, size: 16),
                    label: Text(isAr ? 'إعدادات البروكسي' : 'Proxy Settings'),
                  ),
                if (onRetry != null)
                  (!_needsAuth && !_needsProxy)
                      ? FilledButton.icon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                        )
                      : OutlinedButton.icon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                        ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  (IconData, String, String) _resolveCopy(bool isAr) {
    if (_isOfflineOnly) {
      return (
        Icons.cloud_off_rounded,
        isAr ? 'وضع الأوفلاين مُفعّل' : 'Offline Only Mode is active',
        isAr
            ? 'البث والبحث الأونلاين متوقفين لحفظ البيانات. تقدر ترجع أونلاين أو تشغّل أغانيك المحمّلة.'
            : 'Online browsing and streaming are paused. Go online or open your Downloads.',
      );
    }
    if (_isWifiOnly) {
      return (
        Icons.wifi_off_rounded,
        isAr ? 'وضع الواي فاي فقط مُفعّل' : 'Wi-Fi Only Mode is active',
        isAr
            ? 'اتصل بالواي فاي أو اسمح باستخدام بيانات الهاتف لتشغيل البث.'
            : 'Connect to Wi-Fi or allow mobile data streaming to play.',
      );
    }
    if (_needsProxy) {
      return (
        Icons.public_off_rounded,
        isAr ? 'يوتيوب قيّد الشبكة الحالية' : 'Network restricted by YouTube',
        isAr
            ? 'جرّب تغيير الشبكة أو تفعيل بروكسي من الإعدادات لتجاوز الحظر.'
            : 'Switch networks or enable a proxy in Settings to bypass this restriction.',
      );
    }
    if (_needsAuth) {
      return (
        Icons.shield_outlined,
        isAr ? 'يوتيوب يطلب التحقق من الحساب' : 'YouTube verification required',
        isAr
            ? 'سجّل الدخول بحسابك عبر Google OAuth (الأكثر استقرارًا) لمتابعة التشغيل فورًا.'
            : 'Sign in with Google OAuth (recommended) to restore uninterrupted playback.',
      );
    }
    return (
      Icons.cloud_sync_rounded,
      isAr ? 'تعذر الاتصال بيوتيوب ميوزك' : 'Could not reach YouTube Music',
      isAr
          ? 'تحقق من اتصال الإنترنت وحاول مرة أخرى.'
          : 'Check your connection and try again.',
    );
  }
}

/// Clean sign-in method picker that surfaces Google OAuth Device Flow as the
/// primary reliable option while keeping embedded WebView sign-in as fallback.
class YtmLoginMethodPickerSheet {
  static Future<bool?> show(BuildContext context) async {
    final p = context.palette;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    final choice = await PulsrSheetHelper.showPulsrSheet<String>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr ? 'ربط حساب YouTube Music' : 'Connect YouTube Music',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: AppFontSize.title,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isAr
                    ? 'اختر طريقة تسجيل الدخول لمزامنة أغانيك المفضلة، قوائم التشغيل، والتوصيات المخصصة.'
                    : 'Choose how to sign in to sync your liked songs, playlists, and personalized recommendations.',
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: AppFontSize.bodySmall,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.r12All,
                  side: BorderSide(color: p.accent.withValues(alpha: 0.45)),
                ),
                tileColor: p.accent.withValues(alpha: 0.08),
                leading: Icon(Icons.verified_user_rounded, color: p.accent),
                title: Text(
                  isAr
                      ? 'تسجيل دخول Google (مُوصى به)'
                      : 'Google Device Sign-In (Recommended)',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  isAr
                      ? 'يفتح متصفحك الحقيقي لتجنب حظر WebView ويعمل بثبات أعلى.'
                      : 'Uses your real browser via Google OAuth to avoid WebView sign-in blocks.',
                  style: TextStyle(color: p.textSecondary),
                ),
                trailing: Icon(Icons.chevron_right_rounded, color: p.accent),
                onTap: () => Navigator.of(sheetCtx).pop('oauth'),
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.r12All,
                  side: BorderSide(color: p.hairline),
                ),
                leading: Icon(Icons.language_rounded, color: p.textSecondary),
                title: Text(
                  isAr
                      ? 'تسجيل دخول المتصفح الداخلي (متقدم)'
                      : 'Embedded WebView Sign-In (Advanced)',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  isAr
                      ? 'يحفظ جلسة الكوكيز الكاملة لميزات الويب المتقدمة.'
                      : 'Captures full browser cookies for web-session playback.',
                  style: TextStyle(color: p.textSecondary),
                ),
                trailing:
                    Icon(Icons.chevron_right_rounded, color: p.textTertiary),
                onTap: () => Navigator.of(sheetCtx).pop('webview'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!context.mounted || choice == null) return null;
    if (choice == 'oauth') {
      return YtmOAuthLoginSheet.show(context);
    }
    return YtmWebLoginSheet.show(context);
  }
}
