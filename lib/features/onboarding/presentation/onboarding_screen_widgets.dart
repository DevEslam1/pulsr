part of 'onboarding_screen.dart';

extension _OnboardingScreenWidgets on _OnboardingScreenState {
  // ===========================================================================
  // Step 1: Welcome + Storage/Notification Permissions + Live Scanned Counter
  // ===========================================================================
  Widget _buildStep1(BuildContext context) {
    final p = context.palette;
    final isLandscape = context.isLandscape;

    final heroIcon = Container(
      padding: EdgeInsets.all(isLandscape ? 8 : 14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: p.accent.withValues(alpha: 0.18),
        ),
      ),
      child: Container(
        width: isLandscape ? 64 : 88,
        height: isLandscape ? 64 : 88,
        decoration: BoxDecoration(
          color: p.surfaceCard,
          borderRadius: isLandscape ? AppRadii.r20All : AppRadii.r24All,
          border: Border.all(color: p.hairline, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: p.accent.withValues(alpha: 0.22),
              blurRadius: 32,
              spreadRadius: 2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: isLandscape ? AppRadii.r20All : AppRadii.r24All,
          child: Image.asset(
            'assets/app_icon/app_icon_plus.png',
            width: isLandscape ? 64 : 88,
            height: isLandscape ? 64 : 88,
            fit: BoxFit.cover,
            semanticLabel: context.l10n.appTitle,
          ),
        ),
      ),
    );

    final headingWidget = Semantics(
      header: true,
      child: Text(
        context.l10n.onboardingHeading,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: AppTracking.heading,
              color: p.textPrimary,
            ),
      ),
    );

    final descWidget = Text(
      context.l10n.onboardingPrivacyDesc,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: p.textSecondary,
            height: 1.45,
          ),
    );

    final permissionsCard = Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: p.surfaceCard,
        borderRadius: AppRadii.r20All,
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            label: context.l10n.lastScanTracks(_scannedTrackCount),
            child: Container(
              key: const ValueKey('onboarding_live_track_counter'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: p.accent.withValues(alpha: 0.12),
                borderRadius: AppRadii.r14All,
                border: Border.all(
                  color: p.accent.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.18),
                      borderRadius: AppRadii.r10All,
                    ),
                    child: Icon(
                      _hasScanned
                          ? Icons.library_music_rounded
                          : Icons.radar_rounded,
                      color: p.accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.lastScanTracks(_scannedTrackCount),
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: AppFontSize.bodySmall,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _isLoading
                              ? context.l10n.scanningStorage
                              : (_hasScanned
                                  ? context.l10n.scanCompleted
                                  : context.l10n.scanDeviceStorageForAudio),
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: AppFontSize.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.s2,
                    ),
                    decoration: BoxDecoration(
                      color: _hasScanned
                          ? p.success.withValues(alpha: 0.16)
                          : p.surfaceContainerHigh,
                      borderRadius: AppRadii.full,
                    ),
                    child: Text(
                      '$_scannedTrackCount',
                      style: TextStyle(
                        color: _hasScanned ? p.success : p.accent,
                        fontSize: AppFontSize.label,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_isLoading) ...[
            const SizedBox(height: AppSpacing.xs),
            if (_scanProgress != null && _scanProgress! > 0)
              PulsrProgressBar.determinate(
                value: _scanProgress!,
                color: p.accent,
              )
            else
              PulsrProgressBar.indeterminate(color: p.accent),
          ],
          const SizedBox(height: AppSpacing.sm),

          // Primary Storage & Library Scan Permission Action (overflow-safe Row)
          FilledButton.tonal(
            key: const ValueKey('onboarding_step1_grant_access_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: _hasScanned
                  ? p.success.withValues(alpha: 0.16)
                  : p.accent.withValues(alpha: 0.16),
              foregroundColor: _hasScanned ? p.success : p.accent,
              minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.r14All,
                side: BorderSide(
                  color: (_hasScanned ? p.success : p.accent)
                      .withValues(alpha: 0.35),
                ),
              ),
            ),
            onPressed: _isLoading
                ? null
                : () => _handleGrantAccess(completeOnSuccess: false),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isLoading)
                  PulsrProgressBar.circular(
                    size: 18,
                    strokeWidth: 2,
                    color: p.accent,
                  )
                else
                  Icon(
                    _hasScanned
                        ? Icons.check_circle_rounded
                        : Icons.shield_rounded,
                    size: 20,
                  ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    context.l10n.grantAccess,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppFontSize.body,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),

          // Notification Permission Action Row (>= 48dp hit target)
          Semantics(
            button: true,
            toggled: _notificationsGranted,
            label: context.l10n.notificationPermissionTitle,
            child: InkWell(
              key: const ValueKey('onboarding_notification_permission_btn'),
              borderRadius: AppRadii.r14All,
              onTap: _isLoading ? null : _requestNotificationPermission,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _notificationsGranted
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_none_rounded,
                        color:
                            _notificationsGranted ? p.success : p.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          context.l10n.notificationPermissionTitle,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: AppFontSize.label,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        _notificationsGranted
                            ? Icons.check_circle_rounded
                            : Icons.chevron_right_rounded,
                        color:
                            _notificationsGranted ? p.success : p.textTertiary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final privacyBadge = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: p.surfaceCard,
        borderRadius: AppRadii.r16All,
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.15),
              borderRadius: AppRadii.r10All,
            ),
            child: Icon(
              Icons.verified_user_rounded,
              color: p.accent,
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              context.l10n.privacyGuarantee,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: AppFontSize.caption,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
            maxWidth: PulsrLayoutMetrics.compactDialogMaxWidth),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.s28,
            vertical: isLandscape ? AppSpacing.xxs : AppSpacing.sm,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _animateIfEnabled(
                context,
                heroIcon,
                (a) => a.scale(
                  duration: context.motionMs(400),
                  curve: context.motionCurve(Curves.easeOutBack),
                ),
              ),
              SizedBox(height: isLandscape ? AppSpacing.xs : AppSpacing.md),
              _animateIfEnabled(
                context,
                headingWidget,
                (a) => a
                    .fadeIn(delay: context.motionMs(120))
                    .slideY(begin: 0.08, end: 0),
              ),
              const SizedBox(height: AppSpacing.xs),
              _animateIfEnabled(
                context,
                descWidget,
                (a) => a
                    .fadeIn(delay: context.motionMs(200))
                    .slideY(begin: 0.08, end: 0),
              ),
              SizedBox(height: isLandscape ? AppSpacing.xs : AppSpacing.md),
              _animateIfEnabled(
                context,
                permissionsCard,
                (a) => a.fadeIn(delay: context.motionMs(260)),
              ),
              const SizedBox(height: AppSpacing.xs),
              _animateIfEnabled(
                context,
                privacyBadge,
                (a) => a.fadeIn(delay: context.motionMs(320)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
