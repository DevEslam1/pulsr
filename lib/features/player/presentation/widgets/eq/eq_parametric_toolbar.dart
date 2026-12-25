part of '../equalizer_sheet.dart';

/// 10/32/64-band selector toolbar and vertical band slider bank for Pro Rack Tab 0.
extension _EqParametricToolbar on _EqualizerSheetState {
  Widget _buildBandPlanToolbar({
    required BuildContext context,
    required PlayerCubit cubit,
    required PlayerState state,
    required PulsrPalette p,
    required String? dspBlocked,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;
        final canFitBadge = constraints.maxWidth >= 640;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.l10n.bandsLabel,
                      style: TextStyle(
                          fontSize: AppFontSize.label,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.s2),
                      decoration: BoxDecoration(
                        color: p.surfaceContainer,
                        borderRadius: AppRadii.r8All,
                        border: Border.all(
                          color: p.isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : p.hairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final bandCount in const [10, 32, 64])
                            Semantics(
                              button: true,
                              selected: _activeBandCount(state) == bandCount,
                              label: '${context.l10n.bandsLabel} $bandCount',
                              child: InkWell(
                                borderRadius: AppRadii.r8All,
                                onTap: dspBlocked != null
                                    ? null
                                    : () async {
                                        if (_activeBandCount(state) ==
                                            bandCount) {
                                          return;
                                        }
                                        _mutedBands.clear();
                                        _soloedBands.clear();
                                        await cubit.setBandMode(bandCount);
                                        if (mounted) _setStateSafe(() {});
                                      },
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 30,
                                  ),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.s10,
                                          vertical: AppSpacing.s4),
                                      decoration: BoxDecoration(
                                        color:
                                            _activeBandCount(state) == bandCount
                                                ? p.accent
                                                : p.surfaceContainer
                                                    .withValues(alpha: 0.0),
                                        borderRadius: AppRadii.r8All,
                                      ),
                                      child: Text(
                                        '$bandCount',
                                        style: TextStyle(
                                          fontSize: AppFontSize.caption,
                                          fontWeight: FontWeight.w800,
                                          color: _activeBandCount(state) ==
                                                  bandCount
                                              ? p.onAccent
                                              : p.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (canFitBadge) ...[
                      const SizedBox(width: AppSpacing.xs),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xxs),
                          decoration: BoxDecoration(
                            color: p.accent.withValues(alpha: 0.12),
                            borderRadius: AppRadii.r8All,
                            border: Border.all(
                                color: p.accent.withValues(alpha: 0.25)),
                          ),
                          child: Text(
                            state.eqPreset.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w700,
                              color: p.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(width: AppSpacing.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      toggled: _autoPreampEnabled,
                      label: context.l10n.eqAutoPreamp,
                      child: Tooltip(
                        message: _autoPreampEnabled
                            ? context.l10n.autoPreampActiveClipping
                            : context.l10n.autoPreampOffHint,
                        child: Material(
                          color: _autoPreampEnabled
                              ? p.accent.withValues(alpha: 0.16)
                              : p.surfaceContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.r10All,
                            side: BorderSide(
                              color: _autoPreampEnabled
                                  ? p.accent.withValues(alpha: 0.5)
                                  : (p.isDark
                                      ? Colors.white.withValues(alpha: 0.06)
                                      : p.hairline),
                            ),
                          ),
                          child: InkWell(
                            borderRadius: AppRadii.r10All,
                            onTap: dspBlocked != null
                                ? null
                                : () {
                                    PulsrHaptics.selectionClick();
                                    _setStateSafe(() {
                                      _autoPreampEnabled = !_autoPreampEnabled;
                                      if (_autoPreampEnabled) {
                                        cubit.setPreamp(
                                            EqSheetMath.autoPreampFor(
                                                cubit.state.eqPreset.gains));
                                      }
                                    });
                                  },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal:
                                      isWide ? AppSpacing.s10 : AppSpacing.s8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _autoPreampEnabled
                                          ? Icons.shield_rounded
                                          : Icons.shield_outlined,
                                      size: 16,
                                      color: _autoPreampEnabled
                                          ? p.accent
                                          : p.textSecondary,
                                    ),
                                    if (isWide) ...[
                                      const SizedBox(width: AppSpacing.xxs),
                                      Text(
                                        context.l10n.eqAutoPreamp,
                                        style: TextStyle(
                                          fontSize: AppFontSize.caption,
                                          color: _autoPreampEnabled
                                              ? p.accent
                                              : p.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s6),
                    Semantics(
                      button: true,
                      label: context.l10n.resetToFlat,
                      child: Tooltip(
                        message: context.l10n.resetToFlat,
                        child: Material(
                          color: p.surfaceContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.r10All,
                            side: BorderSide(
                              color: p.isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : p.hairline,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: AppRadii.r10All,
                            onTap: dspBlocked != null
                                ? null
                                : () {
                                    PulsrHaptics.selectionClick();
                                    cubit.resetToFlat();
                                  },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal:
                                      isWide ? AppSpacing.s10 : AppSpacing.s8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.restart_alt_rounded,
                                        size: 16, color: p.textSecondary),
                                    if (isWide) ...[
                                      const SizedBox(width: AppSpacing.xxs),
                                      Text(
                                        context.l10n.resetToFlat,
                                        style: TextStyle(
                                          fontSize: AppFontSize.caption,
                                          color: p.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s6),
                    Semantics(
                      button: true,
                      label: context.l10n.frequencies,
                      child: Tooltip(
                        message: context.l10n.frequencies,
                        child: Material(
                          color: p.accent.withValues(alpha: 0.12),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.r10All,
                            side: BorderSide(
                              color: p.accent.withValues(alpha: 0.28),
                            ),
                          ),
                          child: InkWell(
                            borderRadius: AppRadii.r10All,
                            onTap: dspBlocked != null
                                ? null
                                : () {
                                    PulsrHaptics.lightImpact();
                                    _showCustomFrequencyEditor(cubit, state);
                                  },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal:
                                      isWide ? AppSpacing.s10 : AppSpacing.s8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.tune_rounded,
                                        size: 16, color: p.accent),
                                    if (isWide) ...[
                                      const SizedBox(width: AppSpacing.xxs),
                                      Text(
                                        context.l10n.frequencies,
                                        style: TextStyle(
                                          fontSize: AppFontSize.caption,
                                          color: p.accent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBandSlidersContainer({
    required BuildContext context,
    required PlayerCubit cubit,
    required PlayerState state,
    required PulsrPalette p,
    required bool effectiveEnabled,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md, horizontal: AppSpacing.s6),
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: p.isDark ? Colors.white.withValues(alpha: 0.06) : p.hairline,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bandCount = _activeBandCount(state);
          final frequencies = _activeFrequencies(state);
          const minBandWidth = AppSpacing.minTouchTarget;
          final fitsWithoutScroll = bandCount <= 10 &&
              (context.isTabletLandscape ||
                  constraints.maxWidth >= bandCount * minBandWidth);

          Widget buildSliders() {
            return Row(
              mainAxisAlignment: fitsWithoutScroll
                  ? MainAxisAlignment.spaceEvenly
                  : MainAxisAlignment.start,
              children: List.generate(bandCount, (index) {
                final control = _buildBandControl(
                  index: index,
                  label: index < frequencies.length
                      ? _formatHz(frequencies[index])
                      : '',
                  isEnabled: effectiveEnabled,
                  accentColor: p.accent,
                  trackColor: p.hairline,
                  surfaceColor: p.surface,
                  textColor: p.textPrimary,
                  errorColor: p.error,
                  state: state,
                  cubit: cubit,
                );
                return fitsWithoutScroll
                    ? Expanded(child: control)
                    : SizedBox(width: minBandWidth + 4.0, child: control);
              }),
            );
          }

          if (fitsWithoutScroll) return buildSliders();
          if (bandCount > 10) {
            final isTabletLandscape = Adaptive.isTabletLandscape(context);
            final extraTextHeight = math.max(
              0.0,
              MediaQuery.textScalerOf(context).scale(24.0) - 24.0,
            );
            final bankHeight =
                (isTabletLandscape ? 288.0 : 228.0) + extraTextHeight;
            return SizedBox(
              height: bankHeight,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemExtent: minBandWidth + 4.0,
                addAutomaticKeepAlives: false,
                itemCount: bandCount,
                itemBuilder: (context, index) => Align(
                  alignment: Alignment.topCenter,
                  child: _buildBandControl(
                    index: index,
                    label: index < frequencies.length
                        ? _formatHz(frequencies[index])
                        : '',
                    isEnabled: effectiveEnabled,
                    accentColor: p.accent,
                    trackColor: p.hairline,
                    surfaceColor: p.surface,
                    textColor: p.textPrimary,
                    errorColor: p.error,
                    state: state,
                    cubit: cubit,
                  ),
                ),
              ),
            );
          }
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: buildSliders(),
          );
        },
      ),
    );
  }
}
