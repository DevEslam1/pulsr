part of '../settings_screen.dart';

mixin SettingsSearchResults
    on SettingsSectionPrimitives, State<SettingsScreen> {
  // Requires: provided by the composing class (same library).
  TextEditingController get _searchController;

  // Requires: provided by the composing class (same library).
  String get _searchQuery;
  set _searchQuery(String value);

  // Requires: provided by the composing class (same library).
  set _selectedCategoryId(String value);

  List<_SearchItem>? _memoizedFilteredEntries;
  List<String>? _memoizedFilteredHaystacks;
  bool? _memoizedFilteredIsPro;
  List<_SearchItem>? _memoizedFilteredSourceRef;

  List<_SearchItem>? _memoizedSearchResults;
  String? _memoizedSearchResultsQuery;
  List<_SearchItem>? _memoizedSearchResultsSourceRef;
  List<({bool isHeader, String clusterId, int count, _SearchItem? item})>?
      _memoizedGroupedRows;

  List<_SearchItem>? _memoizedProMatches;
  String? _memoizedProMatchesQuery;
  List<_SearchItem>? _memoizedProMatchesSourceRef;

  static String _searchHaystackFor(_SearchItem e) {
    final buf = StringBuffer()
      ..write(e.title.toLowerCase())
      ..write('\u0000')
      ..write(e.subtitle.toLowerCase())
      ..write('\u0000')
      ..write(e.category.toLowerCase());
    for (final k in e.keywords) {
      buf
        ..write('\u0000')
        ..write(k.toLowerCase());
    }
    return buf.toString();
  }

  @visibleForTesting
  List<dynamic>? get memoizedSearchResults => _memoizedSearchResults;

  Widget _buildSearchResultsList(
    BuildContext context,
    SettingsState state,
    SettingsCubit cubit,
  ) {
    final p = context.palette;
    final query = _searchQuery.trim().toLowerCase();

    // Collect all searchable setting entries (Professional-only entries are
    // hidden while in Normal mode so advanced features don't leak via search).
    final allEntries = _getSearchableEntries(context, state, cubit);
    final List<_SearchItem> entries;
    final List<String> haystacks;
    if (_memoizedFilteredEntries != null &&
        _memoizedFilteredHaystacks != null &&
        _memoizedFilteredIsPro == state.isProfessional &&
        identical(_memoizedFilteredSourceRef, allEntries)) {
      entries = _memoizedFilteredEntries!;
      haystacks = _memoizedFilteredHaystacks!;
    } else {
      _memoizedFilteredSourceRef = allEntries;
      _memoizedFilteredIsPro = state.isProfessional;
      final filtered = <_SearchItem>[];
      final index = <String>[];
      for (final e in allEntries) {
        if (state.isProfessional || !e.pro) {
          filtered.add(e);
          index.add(_searchHaystackFor(e));
        }
      }
      entries = _memoizedFilteredEntries = filtered;
      haystacks = _memoizedFilteredHaystacks = index;
    }

    final List<_SearchItem> results;
    if (_memoizedSearchResults != null &&
        _memoizedSearchResultsQuery == query &&
        identical(_memoizedSearchResultsSourceRef, entries)) {
      results = _memoizedSearchResults!;
    } else {
      _memoizedSearchResultsQuery = query;
      _memoizedSearchResultsSourceRef = entries;
      _memoizedGroupedRows = null;
      final matched = <_SearchItem>[];
      for (var i = 0; i < entries.length; i++) {
        if (haystacks[i].contains(query)) {
          matched.add(entries[i]);
        }
      }
      results = _memoizedSearchResults = matched;
    }

    if (results.isEmpty) {
      final List<_SearchItem> proMatches;
      if (state.isProfessional) {
        proMatches = const <_SearchItem>[];
      } else if (_memoizedProMatches != null &&
          _memoizedProMatchesQuery == query &&
          identical(_memoizedProMatchesSourceRef, allEntries)) {
        proMatches = _memoizedProMatches!;
      } else {
        _memoizedProMatchesQuery = query;
        _memoizedProMatchesSourceRef = allEntries;
        proMatches = _memoizedProMatches = allEntries
            .where((e) => e.pro && _searchHaystackFor(e).contains(query))
            .toList();
      }

      if (proMatches.isNotEmpty) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: p.surfaceContainer,
                borderRadius: AppRadii.r16All,
                border: Border.all(color: p.accent.withValues(alpha: 0.35)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      color: p.accent,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Available in Professional mode',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: AppFontSize.bodyLarge,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  Text(
                    '${proMatches.length} setting${proMatches.length == 1 ? '' : 's'} matching "${_searchQuery.trim()}" '
                    '(${proMatches.take(3).map((e) => e.title).join(', ')}) '
                    'require Professional mode.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: AppFontSize.label,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: () {
                      cubit.setExperienceMode(ExperienceMode.professional);
                    },
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Enable Professional mode'),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      final suggestions = [
        'Equalizer',
        'Theme',
        'Downloads',
        'Smart Audio',
        'Volume',
        'Timer'
      ];
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: p.surfaceContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.hairline),
                ),
                child: Icon(Icons.search_off_rounded,
                    color: p.textTertiary, size: 28),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                context.l10n.settingsNoSettingsFound(_searchQuery),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: AppFontSize.bodyLarge,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.s6),
              Text(
                context.l10n.settingsSearchHint,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: p.textSecondary, fontSize: AppFontSize.label),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.center,
                children: suggestions.map((s) {
                  return ActionChip(
                    label: Text(s,
                        style: TextStyle(
                            fontSize: AppFontSize.caption,
                            color: p.textPrimary)),
                    backgroundColor: p.surfaceContainer,
                    side: BorderSide(color: p.hairline),
                    onPressed: () {
                      _searchController.text = s;
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      );
    }

    // Group results into the <=7 canonical settings clusters so every match
    // sits under a predictable topical banner and supports AppRouter deep-links.
    final List<({bool isHeader, String clusterId, int count, _SearchItem? item})>
        rows;
    if (_memoizedGroupedRows != null) {
      rows = _memoizedGroupedRows!;
    } else {
      const clusterOrder = <String>[
        'playback',
        'audio_dsp',
        'library',
        'online_downloads',
        'appearance',
        'integrations',
        'data_backup',
      ];
      final grouped = <String, List<_SearchItem>>{
        for (final id in clusterOrder) id: <_SearchItem>[],
      };
      for (final item in results) {
        final cid = item.clusterId.isNotEmpty
            ? item.clusterId
            : _defaultClusterFor(item);
        (grouped[cid] ??= <_SearchItem>[]).add(item);
      }

      final builtRows = <({
        bool isHeader,
        String clusterId,
        int count,
        _SearchItem? item
      })>[];
      for (final cid in clusterOrder) {
        final bucket = grouped[cid];
        if (bucket == null || bucket.isEmpty) continue;
        builtRows.add(
            (isHeader: true, clusterId: cid, count: bucket.length, item: null));
        for (final item in bucket) {
          builtRows.add((isHeader: false, clusterId: cid, count: 0, item: item));
        }
      }
      rows = _memoizedGroupedRows = builtRows;
    }

    return ListView.builder(
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: true,
      padding: EdgeInsetsDirectional.only(
        bottom: PulsrLayoutMetrics.scrollBottom(context),
        top: 8,
        start: Adaptive.pagePadding(context),
        end: Adaptive.pagePadding(context),
      ),
      itemCount: rows.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xs, 0, AppSpacing.xs, AppSpacing.sm),
            child: Text(
              context.l10n.settingsResultsCount(results.length),
              style: TextStyle(
                color: p.textTertiary,
                fontSize: AppFontSize.caption,
                fontWeight: FontWeight.w700,
                letterSpacing: AppTracking.label,
              ),
            ),
          );
        }
        final row = rows[i - 1];
        if (row.isHeader) {
          return Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xs, AppSpacing.sm, AppSpacing.xs, AppSpacing.s6),
            child: Row(
              children: [
                Text(
                  _clusterTitle(context, row.clusterId),
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: AppFontSize.label,
                    fontWeight: FontWeight.w800,
                    letterSpacing: AppTracking.label,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s6, vertical: AppSpacing.s2),
                  decoration: BoxDecoration(
                    color: p.surfaceContainerHigh,
                    borderRadius: AppRadii.r6All,
                  ),
                  child: Text(
                    '${row.count}',
                    style: TextStyle(
                      color: p.textTertiary,
                      fontSize: AppFontSize.caption,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        final r = row.item!;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Material(
            color: p.surfaceContainer,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.tileRadius,
              side: BorderSide(color: p.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: _iconBox(context, r.icon),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xxs),
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs, vertical: AppSpacing.s2),
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.18),
                          borderRadius: AppRadii.r6All,
                          border: Border.all(
                            color: p.accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          r.category.toUpperCase(),
                          style: TextStyle(
                            color: p.accent,
                            fontSize: AppFontSize.caption,
                            fontWeight: FontWeight.w800,
                            letterSpacing: AppTracking.medium,
                          ),
                        ),
                      ),
                      if (r.pro) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xxs),
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s6,
                              vertical: AppSpacing.s2),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                p.accent,
                                p.accent.withValues(alpha: 0.7)
                              ],
                            ),
                            borderRadius: AppRadii.r6All,
                          ),
                          child: Text(
                            context.l10n.badgePro,
                            style: TextStyle(
                              color: p.onAccent,
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w900,
                              letterSpacing: AppTracking.wide,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  _buildHighlightedText(
                    r.title,
                    query,
                    baseStyle: TextStyle(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: AppFontSize.body,
                    ),
                    matchStyle: TextStyle(
                      color: p.accent,
                      fontWeight: FontWeight.w900,
                      fontSize: AppFontSize.body,
                    ),
                  ),
                ],
              ),
              subtitle: _buildHighlightedText(
                r.subtitle,
                query,
                baseStyle: TextStyle(
                    color: p.textSecondary, fontSize: AppFontSize.label),
                matchStyle: TextStyle(
                  color: p.accent,
                  fontWeight: FontWeight.w800,
                  fontSize: AppFontSize.label,
                ),
              ),
              trailing: r.trailing ??
                  Icon(Icons.chevron_right_rounded,
                      color: p.textTertiary, size: 20),
              onTap: () {
                final catId = r.categoryId.isNotEmpty
                    ? r.categoryId
                    : _mapCategoryNameToId(r.category, context);
                r.onTap?.call();
                final targetUri = r.deepLinkUri;
                if (targetUri != null) {
                  final router = GoRouter.maybeOf(context);
                  if (router != null) {
                    if (targetUri.startsWith('/settings')) {
                      router.go(targetUri);
                    } else if (r.onTap == null) {
                      router.push(targetUri);
                    }
                  } else {
                    final parsed = Uri.tryParse(targetUri);
                    final sec = parsed?.queryParameters['section'];
                    if (sec != null && sec.isNotEmpty) {
                      (this as SettingsScreenState)._applyDeepLink(
                        categoryId:
                            parsed?.queryParameters['category'] ?? catId,
                        sectionId: sec,
                      );
                    }
                  }
                }
                if (mounted) {
                  setState(() {
                    if (catId.isNotEmpty && catId != 'all') {
                      _selectedCategoryId = catId;
                    }
                    _searchController.clear();
                    _searchQuery = '';
                  });
                }
              },
            ),
          ),
        );
      },
    );
  }

  static String _defaultClusterFor(_SearchItem item) {
    switch (item.categoryId) {
      case 'sound':
        return 'audio_dsp';
      case 'library':
        return 'library';
      case 'network':
        return 'online_downloads';
      case 'look':
        return 'appearance';
      case 'privacy':
      case 'about':
        return 'data_backup';
      default:
        return 'playback';
    }
  }

  static String _clusterTitle(BuildContext context, String clusterId) {
    return switch (clusterId) {
      'playback' => context.l10n.playback,
      'audio_dsp' => context.l10n.settingsClusterAudioDsp,
      'library' => context.l10n.navLibrary,
      'online_downloads' => context.l10n.settingsClusterOnlineDownloads,
      'appearance' => context.l10n.settingsCategoryAppearance,
      'integrations' => context.l10n.settingsClusterIntegrations,
      'data_backup' => context.l10n.settingsClusterDataBackup,
      _ => context.l10n.playback,
    };
  }

  String _mapCategoryNameToId(String catName, BuildContext context) {
    if (catName == context.l10n.settingsCategoryAppearance ||
        catName == context.l10n.settingsSectionAppearanceGestures ||
        catName == context.l10n.gestures) {
      return 'look';
    }
    if (catName == context.l10n.audioAndSound ||
        catName == context.l10n.settingsSearchCategoryAudio ||
        catName == context.l10n.settingsSectionSoundPlayback ||
        catName == context.l10n.playback ||
        catName == context.l10n.settingsCategoryProfiles) {
      return 'sound';
    }
    if (catName == context.l10n.navLibrary ||
        catName == context.l10n.libraryAndScanning ||
        catName == context.l10n.storageAndCache) {
      return 'library';
    }
    if (catName == context.l10n.settingsCategoryOnline ||
        catName == context.l10n.youtubeMusicAndOnline ||
        catName == context.l10n.networkAndProxy) {
      return 'network';
    }
    if (catName == context.l10n.settingsCategoryPrivacy ||
        catName == context.l10n.privacyAndData) {
      return 'privacy';
    }
    if (catName == context.l10n.settingsCategoryAbout ||
        catName == context.l10n.about) {
      return 'about';
    }
    return 'all';
  }

  List<_SearchItem>? _memoizedSearchEntries;
  Locale? _memoizedSearchLocale;
  ({
    bool autoThemeByTime,
    bool highContrast,
    bool dimWhitePoint,
    bool reduceMotion,
    Object? visualDensityMode,
    Object? playerThemeMode,
    Object? playerSliderStyle,
    Object? appButtonStyle,
    Object? visualizerStyle,
    Object? themeColorSource,
    String languageCode,
    int minDurationSec,
    Object? streamingQuality,
  })? _memoizedRelevantFields;

  List<_SearchItem> _getSearchableEntries(
    BuildContext context,
    SettingsState state,
    SettingsCubit cubit,
  ) {
    final currentLocale = Localizations.localeOf(context);
    final relevantFields = (
      autoThemeByTime: state.autoThemeByTime,
      highContrast: state.highContrast,
      dimWhitePoint: state.dimWhitePoint,
      reduceMotion: state.reduceMotion,
      visualDensityMode: state.visualDensityMode,
      playerThemeMode: state.playerThemeMode,
      playerSliderStyle: state.playerSliderStyle,
      appButtonStyle: state.appButtonStyle,
      visualizerStyle: state.visualizerStyle,
      themeColorSource: state.themeColorSource,
      languageCode: state.languageCode,
      minDurationSec: state.minDurationSec,
      streamingQuality: state.streamingQuality,
    );
    if (_memoizedSearchEntries != null &&
        _memoizedSearchLocale == currentLocale &&
        _memoizedRelevantFields == relevantFields) {
      return _memoizedSearchEntries!;
    }
    _memoizedSearchLocale = currentLocale;
    _memoizedRelevantFields = relevantFields;

    final lookCat = context.l10n.settingsSectionAppearanceGestures;
    final soundCat = context.l10n.settingsSectionSoundPlayback;
    final libraryCat = context.l10n.libraryAndScanning;
    final networkCat = AppConfig.ytmEnabled
        ? context.l10n.youtubeMusicAndOnline
        : context.l10n.networkAndProxy;
    final privacyCat = context.l10n.privacyAndData;
    final aboutCat = context.l10n.about;

    return _memoizedSearchEntries = [
      // ════════ 6 TOP-LEVEL DESTINATION ENTRIES ════════
      _SearchItem(
        categoryId: 'sound',
        category: soundCat,
        title: soundCat,
        subtitle: context.l10n.settingsCategoryAudioSubtitle,
        icon: Icons.graphic_eq_rounded,
        keywords: [
          'sound',
          'audio',
          'playback',
          'music',
          'dsp',
          'dac',
          'equalizer',
          'volume',
          'smart audio'
        ],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: lookCat,
        subtitle: context.l10n.settingsCategoryAppearanceSubtitle,
        icon: Icons.palette_outlined,
        keywords: [
          'look',
          'appearance',
          'theme',
          'color',
          'gestures',
          'dark',
          'light',
          'contrast',
          'glass'
        ],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'look');
        },
      ),
      _SearchItem(
        categoryId: 'library',
        category: libraryCat,
        title: libraryCat,
        subtitle: context.l10n.settingsCategoryLibrarySubtitle,
        icon: Icons.library_music_outlined,
        keywords: [
          'library',
          'storage',
          'scan',
          'folders',
          'cache',
          'files',
          'music'
        ],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'library');
        },
      ),
      _SearchItem(
        categoryId: 'network',
        category: networkCat,
        title: networkCat,
        subtitle: context.l10n.settingsCategoryOnlineSubtitle,
        icon: Icons.cloud_outlined,
        keywords: [
          'network',
          'online',
          'ytm',
          'streaming',
          'proxy',
          'download',
          'wifi'
        ],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'network');
        },
      ),
      _SearchItem(
        categoryId: 'privacy',
        category: privacyCat,
        title: privacyCat,
        subtitle: context.l10n.settingsCategoryPrivacySubtitle,
        icon: Icons.shield_outlined,
        keywords: [
          'privacy',
          'data',
          'backup',
          'restore',
          'scrobble',
          'lastfm',
          'offline'
        ],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'privacy');
        },
      ),
      _SearchItem(
        categoryId: 'about',
        category: aboutCat,
        title: aboutCat,
        subtitle:
            context.l10n.settingsCategoryAboutSubtitle(AppConfig.appVersion),
        icon: Icons.info_outline_rounded,
        keywords: [
          'about',
          'version',
          'info',
          'changelog',
          'licenses',
          'specs'
        ],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'about');
        },
      ),

      // ════════ LEAF SETTINGS ENTRIES ════════
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsSearchThemeModeTitle,
        subtitle: context.l10n.settingsSearchThemeModeSubtitle,
        icon: Icons.brightness_auto_rounded,
        keywords: ['theme', 'dark', 'light', 'amoled', 'black', 'mode'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'look');
        },
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.visualDensityTitle,
        subtitle: context.l10n.visualDensitySubtitle,
        icon: Icons.spa_outlined,
        keywords: [
          'visual',
          'density',
          'calm',
          'comfortable',
          'glow',
          'minimal',
          'gradient'
        ],
        trailing: Switch.adaptive(
          value: state.isCalmDensity,
          onChanged: (v) => cubit.setVisualDensityMode(
            v ? VisualDensityMode.calm : VisualDensityMode.comfortable,
          ),
        ),
        onTap: () => cubit.setVisualDensityMode(
          state.isCalmDensity
              ? VisualDensityMode.comfortable
              : VisualDensityMode.calm,
        ),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsSearchAccentColorTitle,
        subtitle: context.l10n.settingsSearchAccentColorSubtitle,
        icon: Icons.color_lens_rounded,
        keywords: [
          'color',
          'accent',
          'palette',
          'tint',
          'pink',
          'blue',
          'orange'
        ],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'look');
        },
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsAutoDarkModeTitle,
        subtitle: context.l10n.settingsAutoDarkModeSubtitle,
        icon: Icons.nightlight_round,
        keywords: ['auto', 'night', 'schedule', 'dark'],
        trailing: Switch.adaptive(
          value: state.autoThemeByTime,
          onChanged: cubit.setAutoThemeByTime,
        ),
        onTap: () => cubit.setAutoThemeByTime(!state.autoThemeByTime),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsSearchHighContrastTitle,
        subtitle: context.l10n.settingsHighContrastSubtitle,
        icon: Icons.contrast_rounded,
        keywords: ['contrast', 'amoled', 'pure black', 'accessibility'],
        trailing: Switch.adaptive(
          value: state.highContrast,
          onChanged: cubit.setHighContrast,
        ),
        onTap: () => cubit.setHighContrast(!state.highContrast),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsDimWhitePointTitle,
        subtitle: context.l10n.settingsDimWhitePointSubtitle,
        icon: Icons.brightness_4_rounded,
        keywords: ['dim', 'white point', 'comfort', 'eye', 'night'],
        trailing: Switch.adaptive(
          value: state.dimWhitePoint,
          onChanged: cubit.setDimWhitePoint,
        ),
        onTap: () => cubit.setDimWhitePoint(!state.dimWhitePoint),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsReduceMotionTitle,
        subtitle: context.l10n.settingsReduceMotionSubtitle,
        icon: Icons.motion_photos_off_rounded,
        keywords: ['motion', 'animation', 'accessibility', 'reduce'],
        trailing: Switch.adaptive(
          value: state.reduceMotion,
          onChanged: cubit.setReduceMotion,
        ),
        onTap: () => cubit.setReduceMotion(!state.reduceMotion),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsUiSoundEffects,
        subtitle: context.l10n.settingsUiSoundEffectsSubtitle,
        icon: Icons.volume_up_rounded,
        keywords: ['sound', 'audio', 'feedback', 'effects', 'click', 'haptic'],
        trailing: ValueListenableBuilder<bool>(
          valueListenable: SoundFeedbackService.enabledNotifier,
          builder: (context, enabled, _) => Switch.adaptive(
            value: enabled,
            onChanged: SoundFeedbackService.setEnabled,
          ),
        ),
        onTap: () => SoundFeedbackService.setEnabled(
            !SoundFeedbackService.enabledNotifier.value),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsSearchNowPlayingThemeTitle,
        subtitle: getThemeModeTitle(state.playerThemeMode, context.l10n),
        icon: Icons.art_track_rounded,
        keywords: [
          'player',
          'vinyl',
          'cassette',
          'waveform',
          'card',
          'lyrics',
          'clean',
          'apple',
          'theme'
        ],
        onTap: () =>
            showThemePickerSheet(context, cubit, state.playerThemeMode),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.seekBarSliderStyleTitle,
        subtitle: switch (state.playerSliderStyle) {
          PlayerSliderStyle.capsule => context.l10n.sliderStyleCapsuleTitle,
          PlayerSliderStyle.normal => context.l10n.sliderStyleNormalShort,
          PlayerSliderStyle.wavy => context.l10n.sliderStyleWavyTitle,
          PlayerSliderStyle.minimal => context.l10n.sliderStyleMinimalTitle,
        },
        icon: Icons.linear_scale_rounded,
        keywords: [
          'slider',
          'seekbar',
          'seek bar',
          'wavy',
          'capsule',
          'normal'
        ],
        onTap: () =>
            showSliderStylePickerSheet(context, cubit, state.playerSliderStyle),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.buttonStyleTitle,
        subtitle: switch (state.appButtonStyle) {
          AppButtonStyle.rectangular => context.l10n.buttonStyleRectangular,
          AppButtonStyle.capsule => context.l10n.buttonStyleCapsule,
          AppButtonStyle.classic => context.l10n.buttonStyleClassic,
        },
        icon: Icons.smart_button_rounded,
        keywords: [
          'button',
          'buttons',
          'rectangular',
          'rectangle',
          'chip',
          'chips',
          'pill',
          'capsule',
          'frosted',
          'glass',
          'style',
          'radio button'
        ],
        onTap: () =>
            showButtonStylePickerSheet(context, cubit, state.appButtonStyle),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.settingsSearchVisualizerStyleTitle,
        subtitle: getVisualizerStyleTitle(state.visualizerStyle, context.l10n),
        icon: Icons.graphic_eq_rounded,
        keywords: ['visualizer', 'spectrum', 'waveform', 'bars', 'frequency'],
        onTap: () => showVisualizerStylePickerSheet(
            context, cubit, state.visualizerStyle),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.colorSource,
        subtitle: getColorSourceTitle(state.themeColorSource, context.l10n),
        icon: Icons.palette_outlined,
        keywords: ['material you', 'dynamic', 'wallpaper', 'artwork'],
        onTap: () =>
            showColorSourcePickerSheet(context, cubit, state.themeColorSource),
      ),
      _SearchItem(
        categoryId: 'look',
        category: lookCat,
        title: context.l10n.language,
        subtitle: getLanguageTitle(state.languageCode, context.l10n),
        icon: Icons.language_rounded,
        keywords: ['language', 'locale', 'arabic', 'english', 'spanish'],
        onTap: () =>
            showLanguagePickerSheet(context, cubit, state.languageCode),
      ),
      _SearchItem(
        categoryId: 'sound',
        category: soundCat,
        title: context.l10n.equalizerAndSoundEffects,
        subtitle: context.l10n.settingsSearchEqualizerSubtitle,
        icon: Icons.equalizer_rounded,
        keywords: [
          'eq',
          'equalizer',
          'bass',
          'treble',
          'sound',
          'dsp',
          'reverb'
        ],
        onTap: () {
          if (PlatformCapabilities.hasEqualizer) {
            EqualizerSheet.show(context);
          } else {
            _searchController.clear();
            setState(() => _selectedCategoryId = 'sound');
          }
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        category: soundCat,
        title: context.l10n.settingsSearchBitPerfectTitle,
        subtitle: context.l10n.settingsSearchBitPerfectSubtitle,
        icon: Icons.album_rounded,
        keywords: ['dac', 'hires', 'bit-perfect', 'sample rate', 'khz', 'usb'],
        pro: true,
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'playback',
        deepLinkUri: '/settings?category=sound&section=playback',
        category: soundCat,
        title: context.l10n.settingsSearchCrossfadeTitle,
        subtitle: context.l10n.settingsSearchCrossfadeSubtitle,
        icon: Icons.play_circle_outline_rounded,
        keywords: ['crossfade', 'gapless', 'transition', 'seconds', 'fade'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'playback',
        category: soundCat,
        title: context.l10n.sleepTimer,
        subtitle: context.l10n.settingsSearchSleepTimerSubtitle,
        icon: Icons.timer_outlined,
        keywords: ['sleep', 'timer', 'stop', 'night'],
        onTap: () => SleepTimerSheet.show(context),
      ),
      _SearchItem(
        categoryId: 'look',
        clusterId: 'appearance',
        deepLinkUri: '/settings?category=look&section=gestures',
        category: lookCat,
        title: context.l10n.settingsSearchSwipeTitle,
        subtitle: context.l10n.settingsSearchSwipeSubtitle,
        icon: Icons.swipe_rounded,
        keywords: ['swipe', 'miniplayer', 'gesture', 'left', 'right', 'volume'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'look');
        },
      ),
      _SearchItem(
        categoryId: 'library',
        clusterId: 'library',
        deepLinkUri: '/settings?category=library&section=library',
        category: libraryCat,
        title: context.l10n.settingsSearchRescanTitle,
        subtitle: context.l10n.settingsSearchRescanSubtitle,
        icon: Icons.refresh_rounded,
        keywords: ['scan', 'refresh', 'library', 'songs', 'tracks', 'storage'],
        onTap: () => cubit.rescanLibrary(),
      ),
      _SearchItem(
        categoryId: 'library',
        clusterId: 'library',
        category: libraryCat,
        title: context.l10n.settingsRebuildSearchIndexTitle,
        subtitle: context.l10n.settingsRebuildSearchIndexSubtitle,
        icon: Icons.manage_search_rounded,
        keywords: ['fts', 'search', 'index', 'rebuild', 'results', 'missing'],
        onTap: () => cubit.rebuildSearchIndex(),
      ),
      _SearchItem(
        categoryId: 'library',
        clusterId: 'playback',
        deepLinkUri: '/quran-mode',
        category: libraryCat,
        title: context.l10n.quranMode,
        subtitle: context.l10n.settingsQuranModeSubtitle,
        icon: Icons.menu_book_rounded,
        keywords: ['quran', 'recitation', 'surah', 'ayah', 'islam'],
        onTap: () => context.push('/quran-mode'),
      ),
      _SearchItem(
        categoryId: 'library',
        clusterId: 'library',
        deepLinkUri: '/hidden-folders',
        category: libraryCat,
        title: context.l10n.hiddenAndExcludedFolders,
        subtitle: context.l10n.settingsSearchHiddenFoldersSubtitle,
        icon: Icons.folder_off_rounded,
        keywords: ['hidden', 'folders', 'exclude', 'voice memos', 'ringtones'],
        onTap: () => context.push('/hidden-folders'),
      ),
      _SearchItem(
        categoryId: 'library',
        clusterId: 'library',
        category: libraryCat,
        title: context.l10n.shortAudioFilter,
        subtitle: context.l10n.ignoreFilesUnder(state.minDurationSec),
        icon: Icons.filter_list_rounded,
        keywords: ['filter', 'short', 'duration', 'seconds'],
        onTap: () =>
            _showDurationFilterDialog(context, cubit, state.minDurationSec),
      ),
      _SearchItem(
        categoryId: 'network',
        clusterId: 'online_downloads',
        deepLinkUri: '/proxy-settings',
        category: networkCat,
        title: context.l10n.proxySettings,
        subtitle: context.l10n.settingsSearchProxySubtitle,
        icon: Icons.vpn_lock_rounded,
        keywords: ['proxy', 'socks5', 'http', 'ip', 'port', 'vpn'],
        pro: true,
        onTap: () => context.push('/proxy-settings'),
      ),
      _SearchItem(
        categoryId: 'network',
        clusterId: 'online_downloads',
        category: networkCat,
        title: context.l10n.settingsSearchQualityTitle,
        subtitle: context.l10n.settingsSearchQualitySubtitle,
        icon: Icons.wifi_tethering_rounded,
        keywords: ['quality', 'bitrate', 'streaming', 'download', 'kbps'],
        onTap: () => showQualityPickerSheet(
          context,
          cubit,
          isStreaming: true,
          currentQuality: state.streamingQuality,
        ),
      ),
      _SearchItem(
        categoryId: 'library',
        clusterId: 'data_backup',
        deepLinkUri: '/settings?category=library&section=storage',
        category: libraryCat,
        title: context.l10n.settingsSearchCacheTitle,
        subtitle: context.l10n.settingsSearchCacheSubtitle,
        icon: Icons.storage_rounded,
        keywords: ['cache', 'storage', 'clear', 'artwork', 'mb', 'disk'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'library');
        },
      ),
      _SearchItem(
        categoryId: 'privacy',
        clusterId: 'integrations',
        deepLinkUri: '/scrobble-stats',
        category: privacyCat,
        title: context.l10n.settingsScrobblingTitle,
        subtitle: context.l10n.settingsSearchScrobblingSubtitle,
        icon: Icons.equalizer_outlined,
        keywords: ['scrobble', 'lastfm', 'listenbrainz', 'stats', 'history'],
        onTap: () => showScrobblerSettingsModal(context),
      ),
      _SearchItem(
        categoryId: 'privacy',
        clusterId: 'data_backup',
        category: privacyCat,
        title: context.l10n.settingsSearchPrivacyTitle,
        subtitle: context.l10n.settingsSearchPrivacySubtitle,
        icon: Icons.security_rounded,
        keywords: ['privacy', 'guarantee', 'offline', 'trackers', 'security'],
        onTap: () => showPrivacyGuaranteeSheet(context),
      ),
      _SearchItem(
        categoryId: 'about',
        clusterId: 'data_backup',
        category: aboutCat,
        title: context.l10n.about,
        subtitle:
            context.l10n.settingsSearchAboutSubtitle(AppConfig.appVersion),
        icon: Icons.info_outline_rounded,
        keywords: ['about', 'version', 'license', 'developer'],
        onTap: () => showAboutSheet(context),
      ),
      // ════════ FULL SECTION COVERAGE & DEEP LINKS ════════
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'audio_dsp',
        deepLinkUri: '/settings?category=sound&section=smart_audio',
        category: soundCat,
        title: context.l10n.smartAudioTitle,
        subtitle: context.l10n.settingsSmartAudioSectionSubtitle,
        icon: Icons.auto_awesome_rounded,
        keywords: ['smart audio', 'autoeq', 'dac', 'adaptive'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'audio_dsp',
        deepLinkUri: '/settings?category=sound&section=output',
        category: soundCat,
        title: context.l10n.settingsHardwareAudioOutput,
        subtitle: context.l10n.settingsAudioOutputDevice,
        icon: Icons.speaker_group_rounded,
        keywords: ['output', 'usb', 'dac', 'bluetooth', 'wired', 'routing'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'audio_dsp',
        deepLinkUri: '/settings?category=sound&section=gain',
        category: soundCat,
        title: context.l10n.expGainTitle,
        subtitle: context.l10n.settingsCategoryAudioSubtitle,
        icon: Icons.volume_up_rounded,
        keywords: ['replaygain', 'gain', 'loudness', 'normalization', 'preamp'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'audio_dsp',
        deepLinkUri: '/settings?category=sound&section=experience',
        category: soundCat,
        title: context.l10n.experienceModeTitle,
        subtitle: context.l10n.experienceModeSubtitle,
        icon: Icons.tune_rounded,
        keywords: ['experience', 'normal', 'professional', 'advanced'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'look',
        clusterId: 'appearance',
        deepLinkUri: '/theme-studio',
        category: lookCat,
        title: context.l10n.themeStudio,
        subtitle: context.l10n.learnMore,
        icon: Icons.palette_rounded,
        keywords: [
          'theme studio',
          'studio',
          'radius',
          'corner',
          'glow',
          'accent',
          'custom',
        ],
        onTap: () {
          _searchController.clear();
          context.push('/theme-studio');
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'audio_dsp',
        deepLinkUri: '/settings?category=sound&section=dsp',
        category: soundCat,
        title: context.l10n.settingsClusterAudioDsp,
        subtitle: context.l10n.settingsSearchEqualizerSubtitle,
        icon: Icons.graphic_eq_rounded,
        keywords: ['dsp', 'viper', 'room correction', 'crossfeed', 'spatial'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'audio_dsp',
        deepLinkUri: '/settings?category=sound&section=profiles',
        category: soundCat,
        title: context.l10n.deviceProfilesTitle,
        subtitle: context.l10n.settingsDeviceProfilesSectionSubtitle,
        icon: Icons.headphones_rounded,
        keywords: ['profile', 'profiles', 'preset', 'device'],
        pro: true,
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'integrations',
        deepLinkUri: '/settings?category=sound&section=automation',
        category: soundCat,
        title: context.l10n.automationRules,
        subtitle: context.l10n.settingsAutomationSectionSubtitle,
        icon: Icons.auto_fix_high_rounded,
        keywords: ['automation', 'rules', 'trigger', 'schedule'],
        pro: true,
        onTap: () => showAutomationRulesSheet(context),
      ),
      _SearchItem(
        categoryId: 'sound',
        clusterId: 'integrations',
        deepLinkUri: '/settings?category=sound&section=cast',
        category: soundCat,
        title: context.l10n.googleCast,
        subtitle: context.l10n.settingsAudioOutputDevice,
        icon: Icons.cast_rounded,
        keywords: ['cast', 'chromecast', 'dlna', 'upnp', 'wireless'],
        onTap: () {
          _searchController.clear();
          setState(() => _selectedCategoryId = 'sound');
        },
      ),
      if (AppConfig.ytmEnabled)
        _SearchItem(
          categoryId: 'network',
          clusterId: 'online_downloads',
          deepLinkUri: '/downloads',
          category: networkCat,
          title: context.l10n.downloadsTitle,
          subtitle: context.l10n.settingsCategoryOnlineSubtitle,
          icon: Icons.download_rounded,
          keywords: ['downloads', 'offline', 'saved', 'queue'],
          onTap: () => context.push('/downloads'),
        ),
      if (AppConfig.isCloudSyncAllowed)
        _SearchItem(
          categoryId: 'privacy',
          clusterId: 'data_backup',
          deepLinkUri: '/cloud-backup',
          category: privacyCat,
          title: context.l10n.backupToCloud,
          subtitle: context.l10n.settingsCategoryPrivacySubtitle,
          icon: Icons.cloud_upload_rounded,
          keywords: ['backup', 'restore', 'cloud', 'export', 'import', 'sync'],
          onTap: () => context.push('/cloud-backup'),
        ),
      _SearchItem(
        categoryId: 'library',
        clusterId: 'library',
        deepLinkUri: '/duplicate-finder',
        category: libraryCat,
        title: context.l10n.duplicateCleaner,
        subtitle: context.l10n.settingsCategoryLibrarySubtitle,
        icon: Icons.find_replace_rounded,
        keywords: ['duplicates', 'dedup', 'cleanup', 'library'],
        onTap: () => context.push('/duplicate-finder'),
      ),
      _SearchItem(
        categoryId: 'library',
        clusterId: 'library',
        deepLinkUri: '/library-stats',
        category: libraryCat,
        title: context.l10n.browseLibraryStats,
        subtitle: context.l10n.settingsCategoryLibrarySubtitle,
        icon: Icons.analytics_outlined,
        keywords: ['stats', 'statistics', 'library', 'summary'],
        onTap: () => context.push('/library-stats'),
      ),
      _SearchItem(
        categoryId: 'about',
        clusterId: 'data_backup',
        deepLinkUri: '/settings?category=about',
        category: aboutCat,
        title: context.l10n.whatsNew,
        subtitle: context.l10n.whatsNewSubtitle(AppConfig.appVersion),
        icon: Icons.new_releases_outlined,
        keywords: ['changelog', 'release', 'whats new', 'updates'],
        onTap: () => showWhatsNewSheet(context),
      ),
    ];
  }

  Widget _buildHighlightedText(
    String text,
    String query, {
    required TextStyle baseStyle,
    required TextStyle matchStyle,
  }) {
    return PulsrHighlightedText(
      text: text,
      query: query,
      baseStyle: baseStyle,
      matchStyle: matchStyle,
    );
  }
}
