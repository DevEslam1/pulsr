part of '../settings_screen.dart';

/// Segment order for the theme-mode [PulsrSegmentedControl]; the selected
/// index maps back to the mode on change.
const List<AppThemeMode> _themeModeOrder = [
  AppThemeMode.system,
  AppThemeMode.light,
  AppThemeMode.dark,
  AppThemeMode.amoled,
];

mixin SettingsAppearanceSection
    on
        SettingsSectionPrimitives,
        SettingsCategoryMetadata,
        State<SettingsScreen> {
  Widget _buildAppearanceSection(
    BuildContext context,
    SettingsState state,
    SettingsCubit cubit,
  ) {
    final p = context.palette;

    return _section(
      context,
      context.l10n.themeAndAppearance,
      context.l10n.settingsAppearanceSectionSubtitle,
      [
        // Theme selector segment
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.themeModeLabel,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: AppFontSize.caption,
                  fontWeight: FontWeight.w800,
                  letterSpacing: AppTracking.overline,
                ),
              ),
              const SizedBox(height: AppSpacing.s10),
              Opacity(
                opacity: state.autoThemeByTime ? 0.45 : 1.0,
                child: IgnorePointer(
                  ignoring: state.autoThemeByTime,
                  child: SizedBox(
                    width: double.infinity,
                    child: PulsrSegmentedControl(
                      fitLabels: true,
                      segments: [
                        PulsrSegment(
                          label: context.l10n.systemDefault,
                          icon: Icons.brightness_auto_rounded,
                        ),
                        PulsrSegment(
                          label: context.l10n.themeLight,
                          icon: Icons.light_mode_rounded,
                        ),
                        PulsrSegment(
                          label: context.l10n.themeDark,
                          icon: Icons.dark_mode_rounded,
                        ),
                        PulsrSegment(
                          label: context.l10n.amoledLabel,
                          icon: Icons.contrast_rounded,
                        ),
                      ],
                      selectedIndex: _themeModeOrder.indexOf(state.themeMode),
                      onChanged: (i) => cubit.setThemeMode(_themeModeOrder[i]),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // UI Personality Picker
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
          child: ValueListenableBuilder<PulsrThemePersonalityId>(
            valueListenable: ThemePersonalityController.personality,
            builder: (context, activeId, _) {
              final active = PulsrThemePersonality.forId(activeId);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'UI Personality',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: AppFontSize.caption,
                          fontWeight: FontWeight.w800,
                          letterSpacing: AppTracking.overline,
                        ),
                      ),
                      Text(
                        active.displayName,
                        style: TextStyle(
                          color: p.accent,
                          fontSize: AppFontSize.caption,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s10),
                  SizedBox(
                    height: 108,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: PulsrThemePersonality.allIds.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.s10),
                      itemBuilder: (context, index) {
                        final id = PulsrThemePersonality.allIds[index];
                        final item = PulsrThemePersonality.forId(id);
                        final isSelected = id == activeId;
                        final cardRadius = item.cardRadius();
                        final miniCardRadius =
                            (8.0 * item.radiusScale).clamp(0.0, 12.0);
                        final miniPillRadius =
                            (999.0 * item.radiusScale).clamp(2.0, 999.0);
                        final cardBg = item.prefersDarkSurface
                            ? (item.prefersAmoled
                                ? Colors.black
                                : AppColors.previewDarkCard)
                            : AppColors.previewLightCard;
                        final miniSurface = item.prefersDarkSurface
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06);
                        final titleColor = item.prefersDarkSurface
                            ? Colors.white
                            : AppColors.previewLightTitle;
                        final taglineColor = item.prefersDarkSurface
                            ? Colors.white.withValues(alpha: 0.65)
                            : AppColors.previewLightTagline;

                        return Semantics(
                          button: true,
                          selected: isSelected,
                          label: '${item.displayName}, ${item.tagline}',
                          child: GestureDetector(
                            onTap: () {
                              PulsrHaptics.selection();
                              ThemePersonalityController.set(id);
                            },
                            child: AnimatedContainer(
                              duration: context.motionMs(200),
                              width: 138,
                              padding: const EdgeInsets.all(AppSpacing.s10),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(cardRadius),
                                border: Border.all(
                                  color: isSelected
                                      ? p.accent
                                      : item.signatureAccent.withValues(
                                          alpha: 0.35),
                                  width: isSelected
                                      ? (item.borderWidth < 1.5
                                          ? 2.0
                                          : item.borderWidth + 0.5)
                                      : item.borderWidth,
                                ),
                                boxShadow:
                                    isSelected && item.glowMultiplier > 0.0
                                        ? [
                                            BoxShadow(
                                              color: p.accent.withValues(
                                                alpha: (0.28 *
                                                        item.glowMultiplier)
                                                    .clamp(0.0, 0.45),
                                              ),
                                              blurRadius: 12,
                                              spreadRadius: 0.5,
                                            ),
                                          ]
                                        : null,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Dual-tone signature gradient bar + check badge
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Container(
                                          height: 5,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                                miniPillRadius),
                                            gradient: LinearGradient(
                                              colors: [
                                                item.signatureAccent,
                                                item.signatureSecondary,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (isSelected) ...[
                                        const SizedBox(width: AppSpacing.xs),
                                        Container(
                                          width: 16,
                                          height: 16,
                                          decoration: BoxDecoration(
                                            color: p.accent,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.check_rounded,
                                            size: 11,
                                            color: p.onAccent,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  // Mini-UI silhouette reflecting real geometry
                                  Container(
                                    height: 26,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.xs,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: miniSurface,
                                      borderRadius: BorderRadius.circular(
                                          miniCardRadius),
                                      border: Border.all(
                                        color: item.signatureAccent
                                            .withValues(alpha: 0.2),
                                        width: item.borderWidth
                                            .clamp(0.5, 1.5),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 14,
                                          height: 14,
                                          decoration: BoxDecoration(
                                            color: item.signatureAccent
                                                .withValues(alpha: 0.85),
                                            borderRadius: BorderRadius.circular(
                                              (4.0 * item.radiusScale)
                                                  .clamp(0.0, 7.0),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Container(
                                            height: 4,
                                            decoration: BoxDecoration(
                                              color: titleColor.withValues(
                                                  alpha: 0.35),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      miniPillRadius),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Container(
                                          width: 22,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: item.signatureSecondary,
                                            borderRadius: BorderRadius.circular(
                                                miniPillRadius),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    item.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: titleColor,
                                      fontSize: AppFontSize.label,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    item.tagline,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: taglineColor,
                                      fontSize: AppFontSize.caption,
                                      fontWeight: FontWeight.w500,
                                      height: 1.15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),

        // Accent Color Palette
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.accentColor,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: AppFontSize.bodySmall,
                    ),
                  ),
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: p.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.hairline),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              PulsrScrollEdgeFade(
                fadeColor: p.surfaceContainer,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      for (final (index, color)
                          in AppColors.customAccents.indexed)
                        Builder(builder: (context) {
                          final isSelected =
                              state.customAccentColorValue == color.toARGB32();
                          final isHighContrast = p.isHighContrast ||
                              (MediaQuery.maybeHighContrastOf(context) ??
                                  false);
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(
                                end: AppSpacing.sm),
                            child: Semantics(
                              button: true,
                              selected: isSelected,
                              label: '${context.l10n.accentColor} ${index + 1}',
                              child: GestureDetector(
                                onTap: () => cubit.setCustomAccentColor(color),
                                child: AnimatedContainer(
                                  duration: context.motionMs(200),
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected
                                          ? p.textPrimary
                                          : (isHighContrast
                                              ? p.borderStrong
                                              : p.hairline),
                                      width: isSelected ? 2.5 : 1.0,
                                    ),
                                    boxShadow: isSelected &&
                                            !p.isCalmDensity &&
                                            !isHighContrast
                                        ? [
                                            BoxShadow(
                                              color:
                                                  color.withValues(alpha: 0.42),
                                              blurRadius: 12,
                                              spreadRadius: 1,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: isSelected
                                      ? Icon(
                                          Icons.check_rounded,
                                          size: 22,
                                          color: AppColors.textOnAccent(color),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        _divider(p),
        _switchTile(
          context,
          Icons.nightlight_round,
          context.l10n.settingsAutoDarkModeTitle,
          context.l10n.settingsAutoDarkModeSubtitle,
          value: state.autoThemeByTime,
          onChanged: cubit.setAutoThemeByTime,
        ),
        if (state.autoThemeByTime) const ThemeScheduleRow(),
        _divider(p),
        _navTile(
          context,
          Icons.art_track_rounded,
          context.l10n.nowPlayingTheme,
          getThemeModeTitle(state.playerThemeMode, context.l10n),
          trailingBadge: context.l10n.settingsBadgeStyle,
          onTap: () =>
              showThemePickerSheet(context, cubit, state.playerThemeMode),
        ),
        _divider(p),
        // The Studio used to be reachable only from Home → Browse more tools,
        // two taps deep in a different tab, while its controls lived in Look.
        _navTile(
          context,
          Icons.palette_rounded,
          context.l10n.themeStudio,
          context.l10n.learnMore,
          onTap: () => context.push('/theme-studio'),
        ),
        _divider(p),
        _navTile(
          context,
          Icons.linear_scale_rounded,
          context.l10n.seekBarSliderStyleTitle,
          switch (state.playerSliderStyle) {
            PlayerSliderStyle.capsule => context.l10n.sliderStyleCapsuleTitle,
            PlayerSliderStyle.normal => context.l10n.sliderStyleNormalShort,
            PlayerSliderStyle.wavy => context.l10n.sliderStyleWavyTitle,
            PlayerSliderStyle.minimal => context.l10n.sliderStyleMinimalTitle,
          },
          trailingBadge: context.l10n.settingsBadgeStyle,
          onTap: () => showSliderStylePickerSheet(
              context, cubit, state.playerSliderStyle),
        ),
        _divider(p),
        _navTile(
          context,
          Icons.smart_button_rounded,
          context.l10n.buttonStyleTitle,
          switch (state.appButtonStyle) {
            AppButtonStyle.rectangular => context.l10n.buttonStyleRectangular,
            AppButtonStyle.capsule => context.l10n.buttonStyleCapsule,
            AppButtonStyle.classic => context.l10n.buttonStyleClassic,
          },
          trailingBadge: context.l10n.settingsBadgeStyle,
          onTap: () =>
              showButtonStylePickerSheet(context, cubit, state.appButtonStyle),
        ),
        _divider(p),
        _navTile(
          context,
          Icons.graphic_eq_rounded,
          context.l10n.visualizerStyle,
          getVisualizerStyleTitle(state.visualizerStyle, context.l10n),
          trailingBadge: context.l10n.settingsBadgeDsp,
          onTap: () => showVisualizerStylePickerSheet(
              context, cubit, state.visualizerStyle),
        ),
        _divider(p),
        _navTile(
          context,
          Icons.palette_outlined,
          context.l10n.colorSource,
          getColorSourceTitle(state.themeColorSource, context.l10n),
          trailingBadge: context.l10n.settingsBadgePalette,
          onTap: () => showColorSourcePickerSheet(
              context, cubit, state.themeColorSource),
        ),
        _divider(p),
        ValueListenableBuilder<DockStackMode>(
          valueListenable: DockStyleController.mode,
          builder: (context, dockMode, _) => _navTile(
            context,
            Icons.vertical_align_bottom_rounded,
            context.l10n.dockStyleTitle,
            dockStyleName(context, dockMode),
            trailingBadge: context.l10n.settingsBadgeStyle,
            onTap: () => DockStylePickerSheet.show(
              context,
              current: dockMode,
              onSelected: DockStyleController.set,
            ),
          ),
        ),
        _divider(p),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md, AppSpacing.s14, AppSpacing.md, AppSpacing.s14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.visualDensityTitle,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: AppFontSize.body,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                context.l10n.visualDensitySubtitle,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: AppFontSize.label,
                ),
              ),
              const SizedBox(height: AppSpacing.s10),
              SizedBox(
                width: double.infinity,
                child: PulsrSegmentedControl(
                  key: const ValueKey('settings_visual_density_segmented'),
                  fitLabels: true,
                  segments: [
                    PulsrSegment(
                      label: context.l10n.visualDensityComfortable,
                      icon: Icons.auto_awesome_rounded,
                    ),
                    PulsrSegment(
                      label: context.l10n.visualDensityCalm,
                      icon: Icons.spa_outlined,
                    ),
                  ],
                  selectedIndex:
                      state.visualDensityMode == VisualDensityMode.calm ? 1 : 0,
                  onChanged: (i) {
                    PulsrHaptics.selection();
                    cubit.setVisualDensityMode(
                      i == 1
                          ? VisualDensityMode.calm
                          : VisualDensityMode.comfortable,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        _divider(p),
        _navTile(
          context,
          Icons.language_rounded,
          context.l10n.language,
          getLanguageTitle(state.languageCode, context.l10n),
          trailingBadge: state.languageCode.toUpperCase(),
          onTap: () =>
              showLanguagePickerSheet(context, cubit, state.languageCode),
        ),
      ],
      key: _catById('look').key,
    );
  }

  /// Consolidated Accessibility & Comfort settings section
  Widget _buildAccessibilitySection(
    BuildContext context,
    SettingsState state,
    SettingsCubit cubit,
  ) {
    final p = context.palette;

    return _section(
      context,
      context.l10n.settingsAccessibilityAndComfort,
      context.l10n.settingsAccessibilityAndComfortSubtitle,
      [
        _switchTile(
          context,
          Icons.contrast_rounded,
          context.l10n.settingsHighContrastTitle,
          context.l10n.settingsHighContrastSubtitle,
          value: state.highContrast,
          onChanged: cubit.setHighContrast,
        ),
        _divider(p),
        _switchTile(
          context,
          Icons.brightness_4_rounded,
          context.l10n.settingsDimWhitePointTitle,
          context.l10n.settingsDimWhitePointSubtitle,
          value: state.dimWhitePoint,
          onChanged: cubit.setDimWhitePoint,
        ),
        _divider(p),
        _switchTile(
          context,
          Icons.motion_photos_off_rounded,
          context.l10n.settingsReduceMotionTitle,
          context.l10n.settingsReduceMotionSubtitle,
          value: state.reduceMotion,
          onChanged: cubit.setReduceMotion,
        ),
        _divider(p),
        _switchTile(
          context,
          Icons.vibration_rounded,
          context.l10n.settingsHapticsTitle,
          context.l10n.settingsHapticsSubtitle,
          value: state.hapticsEnabled,
          onChanged: cubit.setHapticsEnabled,
        ),
        _divider(p),
        ValueListenableBuilder<bool>(
          valueListenable: SoundFeedbackService.enabledNotifier,
          builder: (context, soundEnabled, _) {
            return _switchTile(
              context,
              Icons.volume_up_rounded,
              context.l10n.settingsUiSoundEffects,
              context.l10n.settingsUiSoundEffectsSubtitle,
              value: soundEnabled,
              onChanged: (val) => SoundFeedbackService.setEnabled(val),
            );
          },
        ),
        _divider(p),
        _switchTile(
          context,
          Icons.motion_photos_on_rounded,
          context.l10n.settingsCanvasTitle,
          context.l10n.settingsCanvasSubtitle,
          value: state.canvasEnabled,
          onChanged: cubit.toggleCanvasEnabled,
        ),
        if (state.canvasEnabled) ...[
          _divider(p),
          _switchTile(
            context,
            Icons.fullscreen_rounded,
            context.l10n.settingsCanvasBackdropTitle,
            context.l10n.settingsCanvasBackdropSubtitle,
            value: state.canvasAsBackdrop,
            onChanged: cubit.setCanvasAsBackdrop,
          ),
        ],
        _divider(p),
        _switchTile(
          context,
          Icons.blur_off_rounded,
          context.l10n.settingsDisableBlurTitle,
          context.l10n.settingsDisableBlurSubtitle,
          value: state.disableBlur,
          onChanged: cubit.setDisableBlur,
        ),
        Opacity(
          opacity: state.disableBlur ? 0.45 : 1.0,
          child: IgnorePointer(
            ignoring: state.disableBlur,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.blur_on_rounded, size: 22, color: p.accent),
                      const SizedBox(width: AppSpacing.s14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.settingsLiquidGlassTitle,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: AppFontSize.callout,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s2),
                            Text(
                              context.l10n.settingsLiquidGlassSubtitle,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.label,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${(state.liquidGlassTint * 100).round()}%',
                        style: TextStyle(
                          color: p.accent,
                          fontWeight: FontWeight.w800,
                          fontSize: AppFontSize.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: p.accent,
                      inactiveTrackColor: p.accent.withValues(alpha: 0.15),
                      thumbColor: p.accent,
                      overlayColor: p.accent.withValues(alpha: 0.12),
                      trackHeight: 3,
                    ),
                    child: Slider(
                      value: state.liquidGlassTint,
                      min: 0.0,
                      max: 1.0,
                      divisions: 20,
                      onChanged: cubit.previewLiquidGlassTint,
                      onChangeEnd: cubit.setLiquidGlassTint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
