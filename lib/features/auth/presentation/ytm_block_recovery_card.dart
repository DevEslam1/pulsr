part of 'ytm_web_login_sheet.dart';

bool _shouldScanForBlockText(String currentUrl) {
  if (currentUrl.isEmpty) return false;
  if (currentUrl.contains('/challenge/') ||
      currentUrl.contains('signin/challenge') ||
      currentUrl.contains('/checkpoint/')) {
    return false;
  }
  return currentUrl.contains('accounts.google.com') ||
      currentUrl.contains('music.youtube.com') ||
      currentUrl.contains('youtube.com');
}

extension _YtmBlockRecoveryCard on _YtmWebLoginSheetState {
  // ---------- Google block detection & recovery ladder ----------

  String _uaFor(BrowserIdentity identity) {
    switch (identity) {
      case BrowserIdentity.chromeDesktop:
        return EmbeddedBrowserUa.chromeDesktop;
      case BrowserIdentity.safariMobile:
        return EmbeddedBrowserUa.safariMobile;
      case BrowserIdentity.desktop:
        return EmbeddedBrowserUa.desktop;
      case BrowserIdentity.mobile:
        // The "mobile" identity is the runtime-derived, coherent one — use the
        // resolved WebView UA rather than the stale packaged constant.
        return _resolvedUserAgent;
    }
  }

  /// URL-level block signals: the dedicated `signin/blocked` path, or the
  /// ServiceLogin / signin pages carrying an explicit error parameter.
  bool _matchesBlockedUrl(Uri? uri) {
    if (uri == null) return false;
    final path = uri.path.toLowerCase();
    if (path.contains('signin/blocked')) return true;
    // An `error` / `errorCode` parameter is extremely common on ordinary
    // sign-in failures (wrong password, disabled account); treating any of
    // them as the embedded-browser block put the recovery card — and its
    // cookie wipe — over a page that was still perfectly usable. Only the
    // UA-refusal codes count; everything else is left to the page-text scan.
    const blockErrorValues = <String>{
      'disallowed_useragent',
      'browser_not_supported',
      'blocked',
    };
    final error = uri.queryParameters['error']?.toLowerCase();
    return error != null && blockErrorValues.contains(error);
  }

  bool _shouldScanForBlockPage() {
    if (_blockCooldownStopwatch.isRunning &&
        _blockCooldownStopwatch.elapsed < const Duration(seconds: 8)) {
      return false;
    }
    if (_lastBlockScanStopwatch.elapsed < const Duration(milliseconds: 2500)) {
      return false;
    }
    _lastBlockScanStopwatch.reset();
    return true;
  }

  /// Lightweight throttled JS evaluation: looks for Google's block-page
  /// phrases in the document title/body text (first 4 KB, lowercased).
  Future<bool> _scanPageForBlockText(InAppWebViewController controller) async {
    if (_disposed) return false;
    try {
      final currentUrl =
          (await controller.getUrl())?.toString().toLowerCase() ?? '';
      if (!_shouldScanForBlockText(currentUrl)) {
        return false;
      }

      final raw = await controller.evaluateJavascript(source: '''
(() => {
  try {
    var t = (document.title || '');
    var b = '';
    try { b = (document.body && (document.body.innerText || document.body.textContent)) || ''; } catch (e) {}
    var full = (t + '|' + b).slice(0, 8000).toLowerCase();

    // 2-Step Verification / CAPTCHA challenge is active authentication, NOT a block
    if (full.includes('2-step') ||
        full.includes('check your phone') ||
        full.includes('tap yes') ||
        full.includes('google sent a notification') ||
        full.includes('verification code') ||
        full.includes('security key') ||
        full.includes('authenticator') ||
        full.includes('enter the code') ||
        full.includes('type the text') ||
        full.includes('captcha')) {
      window.__googleBlockDetected = false;
      return '';
    }

    if (window.__googleBlockDetected) return "this browser or app may not be secure";
    return full;
  } catch (e) { return ''; }
})()''');
      final text = raw?.toString().toLowerCase() ?? '';
      if (text.isEmpty) return false;
      if (text.contains('2-step') ||
          text.contains('check your phone') ||
          text.contains('tap yes') ||
          text.contains('google sent a notification') ||
          text.contains('verification code') ||
          text.contains('security key') ||
          text.contains('authenticator') ||
          text.contains('enter the code') ||
          text.contains('type the text') ||
          text.contains('captcha')) {
        return false;
      }
      for (final phrase in _YtmWebLoginSheetState._blockPhrases) {
        if (text.contains(phrase)) return true;
      }
      // The generic heading only counts together with a companion phrase.
      if (text.contains(_YtmWebLoginSheetState._blockHeading) &&
          _YtmWebLoginSheetState._blockHeadingCompanions.any(text.contains)) {
        return true;
      }
    } catch (e, st) {
      _handleWebViewError('_scanPageForBlockText failed', e, st);
    }
    return false;
  }

  /// Entry point when Google blocks the embedded browser.
  /// Advances through the bounded [GoogleBlockRecovery] identity ladder before
  /// exposing the manual recovery card once automatic retries are exhausted.
  Future<void> _handleGoogleBlock() async {
    if (!mounted || _disposed || widget.isBrowseMode) return;
    // Already recovering or showing recovery options.
    if (_blockStatus != null || _blockExhausted) return;

    final step = _blockRecovery.onBlocked();
    if (step == null) {
      debugPrint(
          '[YtmWebLogin] Google block detected — presenting recovery options.');
      _setStateSafe(() {
        _blockExhausted = true;
        _blockStatus = null;
      });
      return;
    }

    final nextIdentity = step.nextIdentity;
    _uaIdentityOverride = nextIdentity;
    final isDesktop = nextIdentity == BrowserIdentity.desktop ||
        nextIdentity == BrowserIdentity.chromeDesktop;
    _setStateSafe(() {
      _blockStatus =
          context.l10n.reloadingIdentity(_identityLabel(nextIdentity));
    });
    await _clearWebViewCookiesAndCache();
    if (!mounted || _disposed) return;

    await _applyWebViewIdentity(
      _webViewController,
      userAgent: _uaFor(nextIdentity),
      contentMode: isDesktop
          ? UserPreferredContentMode.DESKTOP
          : UserPreferredContentMode.MOBILE,
    );
    if (!mounted || _disposed) return;

    _blockCooldownStopwatch
      ..reset()
      ..start();
    await _navigateTo(widget.isBrowseMode
        ? 'https://music.youtube.com'
        : _YtmWebLoginSheetState.googleSignInUrl);
    if (mounted && !_disposed) {
      _setStateSafe(() => _blockStatus = null);
    }
  }

  /// Pushes a user-agent (and optionally a content mode) onto the live WebView
  /// without discarding everything else it was configured with.
  ///
  /// `setSettings` replaces the whole settings object, so handing it a freshly
  /// constructed `InAppWebViewSettings(userAgent: …)` reset every other field to
  /// its default. That silently undid the configuration this sheet depends on to
  /// look like a real browser to Google — `requestedWithHeaderOriginAllowList`
  /// (the empty set that suppresses `X-Requested-With: com.pulsr.music`, the
  /// header Google uses to spot an embedded WebView and refuse sign-in),
  /// `thirdPartyCookiesEnabled`/`sharedCookiesEnabled` (without which the login
  /// never lands in the jar we read), `domStorageEnabled`, and
  /// `useShouldOverrideUrlLoading` (which the OAuth redirect chain runs through).
  /// So the block-recovery path, whose entire job is to look *less* like a bot,
  /// was making the next attempt look more like one.
  /// Returns [base] with [userAgent] (and optionally [contentMode]) applied,
  /// creating a properly configured settings object when there is no base.
  ///
  /// `setSettings` replaces the whole object, so this must start from the
  /// installed settings — a bare `InAppWebViewSettings(userAgent: …)` wiped the
  /// flags the login flow depends on (see [_applyWebViewIdentity]).
  InAppWebViewSettings _settingsWithIdentity(
    InAppWebViewSettings? base, {
    required String userAgent,
    UserPreferredContentMode? contentMode,
  }) {
    final next = base?.copy() ??
        YtmWebLoginSheet.buildDefaultSettings(userAgent: userAgent);
    next.userAgent = userAgent;
    if (contentMode != null) next.preferredContentMode = contentMode;
    return next;
  }

  Future<void> _applyWebViewIdentity(
    InAppWebViewController? controller, {
    required String userAgent,
    UserPreferredContentMode? contentMode,
  }) async {
    if (!mounted || _disposed) return;
    final base = _settingsWithIdentity(
      _settings,
      userAgent: userAgent,
      contentMode: contentMode,
    );
    // Keep the field in step with the WebView, so the next call copies from what
    // is actually installed rather than from the initial value.
    _settings = base;
    // No live handle: the identity is stored in _settings and a restarted
    // WebView will be created with it. Calling setSettings on a disposed
    // controller throws invalid_instance_id and made the recovery card look
    // like it had failed.
    if (controller == null || _webViewGone || _disposed || !mounted) return;
    try {
      await controller.setSettings(settings: base);
    } catch (e, st) {
      _handleWebViewError('_applyWebViewIdentity setSettings failed', e, st);
    }
    if (!mounted || _disposed) return;
  }

  /// Recovery card "Retry": manual full ladder — reset attempts, clean
  /// session, default identity selection, reload.
  Future<void> _manualRetryFromBlock() async {
    if (!mounted || _disposed) return;
    _blockRecovery.reset();
    _uaIdentityOverride = null;
    _hadSuccessfulYtLoad = false;
    _mismatchAutoNavCount = 0;
    if (mounted && !_disposed) {
      _setStateSafe(() {
        _blockExhausted = false;
        _blockStatus = context.l10n.retryingCleanSession;
      });
    }
    await _clearWebViewCookiesAndCache();
    if (!mounted || _disposed) return;

    await _applyWebViewIdentity(
      _webViewController,
      userAgent: mobileUserAgent,
      contentMode: UserPreferredContentMode.MOBILE,
    );
    if (!mounted || _disposed) return;

    _blockCooldownStopwatch
      ..reset()
      ..start();
    await _navigateTo(widget.isBrowseMode
        ? 'https://music.youtube.com'
        : _YtmWebLoginSheetState.googleSignInUrl);
    if (mounted && !_disposed) _setStateSafe(() => _blockStatus = null);
  }

  String _identityLabel(BrowserIdentity id) {
    switch (id) {
      case BrowserIdentity.chromeDesktop:
        return context.l10n.browserIdentityChromeDesktop;
      case BrowserIdentity.mobile:
        return context.l10n.browserIdentityChromeMobile;
      case BrowserIdentity.safariMobile:
        return context.l10n.browserIdentitySafariMobile;
      case BrowserIdentity.desktop:
        return context.l10n.browserIdentityFirefoxDesktop;
    }
  }

  /// Recovery card identity toggle: switch UA mode and reload in place.
  Future<void> _switchIdentityManually(BrowserIdentity identity) async {
    if (!mounted || _disposed) return;
    _uaIdentityOverride = identity;
    final isDesktop = identity == BrowserIdentity.desktop ||
        identity == BrowserIdentity.chromeDesktop;
    if (mounted && !_disposed) {
      _setStateSafe(() {
        _blockExhausted = false;
        _blockStatus = context.l10n.reloadingIdentity(_identityLabel(identity));
      });
    }
    await _clearWebViewCookiesAndCache();
    if (!mounted || _disposed) return;

    await _applyWebViewIdentity(
      _webViewController,
      userAgent: _uaFor(identity),
      contentMode: isDesktop
          ? UserPreferredContentMode.DESKTOP
          : UserPreferredContentMode.MOBILE,
    );
    if (!mounted || _disposed) return;

    _blockCooldownStopwatch
      ..reset()
      ..start();
    await _navigateTo(widget.isBrowseMode
        ? 'https://music.youtube.com'
        : _YtmWebLoginSheetState.googleSignInUrl);
    if (mounted && !_disposed) _setStateSafe(() => _blockStatus = null);
  }

  /// Shown in place of the WebView once both automatic retries against
  /// Google's embedded-browser block were exhausted.
  Widget _buildBlockRecoveryCard(PulsrPalette p) {
    final currentIdentity = _uaIdentityOverride ?? BrowserIdentity.mobile;
    // Cycle to the next identity in the ladder order
    const ladder = [
      BrowserIdentity.chromeDesktop,
      BrowserIdentity.mobile,
      BrowserIdentity.safariMobile,
      BrowserIdentity.desktop,
    ];
    final currentIdx = ladder.indexOf(currentIdentity);
    final otherIdentity = ladder[(currentIdx + 1) % ladder.length];

    String identityLabel(BrowserIdentity id) => _identityLabel(id);

    IconData identityIcon(BrowserIdentity id) {
      switch (id) {
        case BrowserIdentity.chromeDesktop:
          return Icons.desktop_windows_rounded;
        case BrowserIdentity.mobile:
          return Icons.smartphone_rounded;
        case BrowserIdentity.safariMobile:
          return Icons.phone_iphone_rounded;
        case BrowserIdentity.desktop:
          return Icons.laptop_windows_rounded;
      }
    }

    return Semantics(
      liveRegion: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s20, vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: p.error.withValues(alpha: 0.08),
                borderRadius: AppRadii.r14All,
                border: Border.all(color: p.error.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.gpp_bad_rounded, color: p.error, size: 22),
                      const SizedBox(width: AppSpacing.s10),
                      Expanded(
                        child: Text(
                          context.l10n.browseGoogleBlocking,
                          style: TextStyle(
                              color: p.textPrimary,
                              fontSize: AppFontSize.callout,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s10),
                  Text(
                    context.l10n.browseGoogleBlockingBody,
                    style: TextStyle(
                        color: p.textSecondary,
                        fontSize: AppFontSize.label,
                        height: 1.4),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${context.l10n.browseCurrentIdentity}: ${identityLabel(currentIdentity)}',
                    style: TextStyle(
                        color: p.textTertiary,
                        fontSize: AppFontSize.caption,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s14),
            // Primary Action: Google TV Sign-In
            FilledButton.icon(
              onPressed: () async {
                final ok = await YtmOAuthLoginSheet.show(context);
                if (ok == true && mounted && Navigator.of(context).canPop()) {
                  Navigator.of(context).pop(true);
                }
              },
              icon: const Icon(Icons.tv_rounded, size: 18),
              label: Text(context.l10n.googleTvSignIn,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                shape: RoundedRectangleBorder(borderRadius: AppRadii.r12All),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            // Secondary Tonal Action: Retry
            FilledButton.icon(
              onPressed: _manualRetryFromBlock,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.l10n.retry,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              style: FilledButton.styleFrom(
                backgroundColor: p.surfaceContainerHigh,
                foregroundColor: p.textPrimary,
                minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                shape: RoundedRectangleBorder(borderRadius: AppRadii.r12All),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            // Collapsible advanced fallbacks
            Theme(
              data:
                  Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(top: AppSpacing.xs),
                iconColor: p.textSecondary,
                collapsedIconColor: p.textTertiary,
                title: Text(
                  context.l10n.moreRecoveryOptions,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: AppFontSize.label,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _switchIdentityManually(otherIdentity),
                    icon: Icon(identityIcon(otherIdentity), size: 18),
                    label: Text(
                        context.l10n.tryIdentity(identityLabel(otherIdentity)),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.textPrimary,
                      side: BorderSide(color: p.hairline),
                      minimumSize:
                          const Size.fromHeight(AppSpacing.minTouchTarget),
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      shape:
                          RoundedRectangleBorder(borderRadius: AppRadii.r12All),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  OutlinedButton.icon(
                    onPressed: () {
                      _setStateSafe(() => _blockExhausted = false);
                      _navigateTo('https://music.youtube.com');
                    },
                    icon: const Icon(Icons.music_note_rounded, size: 18),
                    label: Text(context.l10n.openYtmWebDirect,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.textPrimary,
                      side: BorderSide(color: p.hairline),
                      minimumSize:
                          const Size.fromHeight(AppSpacing.minTouchTarget),
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      shape:
                          RoundedRectangleBorder(borderRadius: AppRadii.r12All),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  OutlinedButton.icon(
                    onPressed: () => _showManualCookieDialog(context),
                    icon: const Icon(Icons.vpn_key_rounded, size: 18),
                    label: Text(context.l10n.importCookiesToken,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.textPrimary,
                      side: BorderSide(color: p.hairline),
                      minimumSize:
                          const Size.fromHeight(AppSpacing.minTouchTarget),
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      shape:
                          RoundedRectangleBorder(borderRadius: AppRadii.r12All),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s10),
            Text(
              context.l10n.googleBlockTip,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: p.textTertiary, fontSize: AppFontSize.caption),
            ),
          ],
        ),
      ),
    );
  }
}
