part of 'ytm_web_login_sheet.dart';

/// Ensures that any YouTube Music URL carries explicit gl/hl parameters
/// derived from the device locale (YtmLocale, EG/en fallback).
String _withGeoParams(String url) {
  final uri = Uri.tryParse(url);
  final host = uri?.host.toLowerCase();
  if (host == 'music.youtube.com' ||
      (host?.endsWith('.music.youtube.com') ?? false)) {
    return YtmLocale.withLocaleParams(url);
  }
  return url;
}

bool _shouldScanGeoBlockUrl(String url) {
  if (url.isEmpty) return false;
  final lower = url.toLowerCase();
  return lower.contains('music.youtube.com') || lower.contains('youtube.com');
}

extension _YtmGeoBlockBanner on _YtmWebLoginSheetState {
  Future<bool> _scanPageForGeoBlock(InAppWebViewController controller) async {
    try {
      final url = (await controller.getUrl())?.toString() ?? '';
      if (!_shouldScanGeoBlockUrl(url)) return false;

      final raw = await controller.evaluateJavascript(source: '''
(() => {
  try {
    var text = (document.body && (document.body.innerText || document.body.textContent)) || '';
    var lower = text.toLowerCase();
    return lower.includes('not available in your area') ||
           lower.includes('not available in your country') ||
           lower.includes("isn't available in your country") ||
           lower.includes("isn't available in your region") ||
           lower.includes('not available in your region') ||
           lower.includes('غير متوفر في منطقتك') ||
           lower.includes('غير متاح في منطقتك');
  } catch (e) { return false; }
})()''');
      return raw == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _forceEgRegionReload() async {
    if (mounted) _setStateSafe(() => _isGeoBlocked = false);
    try {
      final cookieManager = CookieManager.instance();
      await cookieManager.setCookie(
        url: WebUri('https://music.youtube.com'),
        name: 'PREF',
        value: 'f1=50000000&gl=EG&hl=en',
        domain: '.youtube.com',
        path: '/',
      );
    } catch (e, st) {
      ErrorLogger.log('Failed to set PREF region cookie',
          error: e, stackTrace: st, category: 'YtmWebLogin');
    }
    await _navigateTo('https://music.youtube.com/?gl=EG&hl=en');
  }

  Widget _buildGeoBlockBanner(PulsrPalette p) {
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.xxs),
        padding: const EdgeInsets.all(AppSpacing.s10),
        decoration: BoxDecoration(
          color: p.warningSoft,
          borderRadius: AppRadii.r10All,
          border: Border.all(color: p.warning.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.public_off_rounded, color: p.warning, size: 17),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    context.l10n.ytmRestricted,
                    style: TextStyle(
                      fontSize: AppFontSize.label,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              context.l10n.ipOutsideYtm,
              style: TextStyle(
                  fontSize: AppFontSize.caption, color: p.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                FilledButton.icon(
                  onPressed: _forceEgRegionReload,
                  icon: const Text('🇪🇬',
                      style: TextStyle(fontSize: AppFontSize.label)),
                  label: Text(context.l10n.forceEgypt,
                      style: TextStyle(fontSize: AppFontSize.caption)),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s10, vertical: AppSpacing.xxs),
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                OutlinedButton.icon(
                  onPressed: () => _navigateTo('https://www.youtube.com'),
                  icon: const Icon(Icons.video_library_rounded, size: 13),
                  label: Text(context.l10n.openYtWeb,
                      style: TextStyle(fontSize: AppFontSize.caption)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s10, vertical: AppSpacing.xxs),
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
