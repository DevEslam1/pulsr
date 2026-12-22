part of 'command_palette_sheet.dart';

enum CommandPaletteSection {
  recent,
  navigation,
  actions,
  settings,
}

class CommandPaletteItem {
  final String id;
  final String title;
  final String? subtitle;
  final IconData icon;
  final CommandPaletteSection section;
  final List<String> keywords;
  final String? shortcut;
  final void Function(BuildContext context) onSelect;

  const CommandPaletteItem({
    required this.id,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.section,
    this.keywords = const [],
    this.shortcut,
    required this.onSelect,
  });

  bool matches(String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return true;
    final tokens = trimmed.split(RegExp(r'\s+'));
    final haystack = <String>[
      title.toLowerCase(),
      if (subtitle != null) subtitle!.toLowerCase(),
      if (shortcut != null) shortcut!.toLowerCase(),
      for (final k in keywords) k.toLowerCase(),
    ].join(' ');
    return tokens.every((token) => haystack.contains(token));
  }
}

class _PaletteEntry {
  final CommandPaletteItem item;
  final CommandPaletteSection displaySection;

  const _PaletteEntry({
    required this.item,
    required this.displaySection,
  });
}

extension _CommandPaletteRegistryX on _CommandPaletteSheetState {
  List<_PaletteEntry> _buildVisibleEntries(List<CommandPaletteItem> allItems) {
    if (_query.isNotEmpty) {
      return [
        for (final item in allItems)
          if (item.matches(_query))
            _PaletteEntry(item: item, displaySection: item.section),
      ];
    }

    final byId = <String, CommandPaletteItem>{
      for (final item in allItems) item.id: item,
    };
    final entries = <_PaletteEntry>[];
    final recentIdSet = <String>{};
    for (final recentId in CommandPaletteSheet._recentActionIds
        .take(CommandPaletteSheet.maxRecentActions)) {
      final match = byId[recentId];
      if (match != null && recentIdSet.add(recentId)) {
        entries.add(
          _PaletteEntry(
            item: match,
            displaySection: CommandPaletteSection.recent,
          ),
        );
      }
    }
    for (final item in allItems) {
      if (recentIdSet.contains(item.id)) continue;
      entries.add(_PaletteEntry(item: item, displaySection: item.section));
    }
    return entries;
  }

  List<CommandPaletteItem> _buildAllItems(
    BuildContext context, {
    PlayerState? playerState,
  }) {
    final l10n = context.l10n;
    final isPlaying = playerState?.isPlaying ?? false;
    final isFavorite = playerState?.currentSong?.isFavorite ?? false;
    final isMuted = playerState?.isMuted ?? false;
    final shuffleEnabled = playerState?.isShuffle ?? false;

    return [
      // 1. Navigation
      CommandPaletteItem(
        id: 'nav_home',
        title: l10n.navHome,
        icon: Icons.home_rounded,
        section: CommandPaletteSection.navigation,
        keywords: ['start', 'main', 'feed', 'discover'],
        onSelect: (ctx) => ctx.go('/'),
      ),
      CommandPaletteItem(
        id: 'nav_library',
        title: l10n.navLibrary,
        icon: Icons.library_music_rounded,
        section: CommandPaletteSection.navigation,
        keywords: [
          'songs',
          'tracks',
          'albums',
          'artists',
          'folders',
          'genres',
          'years'
        ],
        onSelect: (ctx) => ctx.go('/library'),
      ),
      CommandPaletteItem(
        id: 'nav_search',
        title: l10n.navSearch,
        icon: Icons.search_rounded,
        section: CommandPaletteSection.navigation,
        keywords: ['find', 'query', 'lookup'],
        onSelect: (ctx) => ctx.go('/search'),
      ),
      CommandPaletteItem(
        id: 'nav_playlists',
        title: l10n.navPlaylists,
        icon: Icons.queue_music_rounded,
        section: CommandPaletteSection.navigation,
        keywords: ['mix', 'collection'],
        onSelect: (ctx) => ctx.go('/playlists'),
      ),
      CommandPaletteItem(
        id: 'nav_favorites',
        title: l10n.favorites,
        icon: Icons.favorite_rounded,
        section: CommandPaletteSection.navigation,
        keywords: ['loved', 'stars', 'liked'],
        onSelect: (ctx) => ctx.push('/favorites'),
      ),
      CommandPaletteItem(
        id: 'nav_queue',
        title: l10n.queue,
        icon: Icons.format_list_numbered_rounded,
        section: CommandPaletteSection.navigation,
        shortcut: 'Q',
        keywords: ['queue', 'up next', 'tracks', 'slots', 'playing'],
        onSelect: (ctx) => ctx.push('/queue'),
      ),
      CommandPaletteItem(
        id: 'nav_radio',
        title: l10n.radioTitle,
        subtitle: l10n.commandPaletteNavRadioSubtitle,
        icon: Icons.radio_rounded,
        section: CommandPaletteSection.navigation,
        keywords: [
          'radio',
          'stream',
          'broadcast',
          'stations',
          'live',
          'quran',
          'recitation',
        ],
        onSelect: (ctx) => ctx.push('/radio'),
      ),
      CommandPaletteItem(
        id: 'nav_diagnostics',
        title: l10n.commandPaletteNavDiagnostics,
        subtitle: l10n.commandPaletteNavDiagnosticsSubtitle,
        icon: Icons.monitor_heart_rounded,
        section: CommandPaletteSection.navigation,
        keywords: [
          'diagnostics',
          'logs',
          'bundle',
          'usb',
          'safe mode',
          'bug',
          'report',
          'troubleshoot',
        ],
        onSelect: (ctx) => ctx.push('/diagnostics'),
      ),
      CommandPaletteItem(
        id: 'nav_audio_profiles',
        title: l10n.commandPaletteNavAudioProfiles,
        subtitle: l10n.commandPaletteNavAudioProfilesSubtitle,
        icon: Icons.badge_rounded,
        section: CommandPaletteSection.navigation,
        keywords: [
          'profiles',
          'audio profiles',
          'sound profile',
          'preset',
          'dsp',
          'dac',
        ],
        onSelect: (ctx) => ctx.push('/audio-profiles'),
      ),
      CommandPaletteItem(
        id: 'nav_dlna',
        title: l10n.commandPaletteNavDlna,
        subtitle: l10n.commandPaletteNavDlnaSubtitle,
        icon: Icons.cast_rounded,
        section: CommandPaletteSection.navigation,
        keywords: [
          'dlna',
          'upnp',
          'cast',
          'stream',
          'renderer',
          'network audio',
          'wifi speaker',
        ],
        onSelect: (ctx) => ctx.push('/dlna'),
      ),
      CommandPaletteItem(
        id: 'nav_podcasts_audiobooks',
        title: l10n.commandPaletteNavPodcasts,
        subtitle: l10n.commandPaletteNavPodcastsSubtitle,
        icon: Icons.podcasts_rounded,
        section: CommandPaletteSection.navigation,
        keywords: [
          'podcast',
          'podcasts',
          'audiobook',
          'audiobooks',
          'spoken',
          'bookmark',
          'resume',
        ],
        onSelect: (ctx) => ctx.push(
          '/genre',
          extra: const GenreItem(name: 'Podcasts', songCount: 0),
        ),
      ),
      CommandPaletteItem(
        id: 'nav_downloads',
        title: l10n.downloadsTitle,
        icon: Icons.download_rounded,
        section: CommandPaletteSection.navigation,
        keywords: ['offline', 'cache', 'files'],
        onSelect: (ctx) => ctx.push('/downloads'),
      ),
      CommandPaletteItem(
        id: 'nav_smart_playlists',
        title: l10n.smartPlaylists,
        icon: Icons.auto_awesome_rounded,
        section: CommandPaletteSection.navigation,
        keywords: ['rules', 'filters', 'smart'],
        onSelect: (ctx) => ctx.push('/smart-playlist-builder'),
      ),
      CommandPaletteItem(
        id: 'nav_recents',
        title: l10n.history,
        icon: Icons.history_rounded,
        section: CommandPaletteSection.navigation,
        keywords: ['recent', 'played', 'last'],
        onSelect: (ctx) => ctx.push('/recents'),
      ),

      // 2. Actions
      CommandPaletteItem(
        id: 'action_play_pause',
        title: l10n.commandPaletteActionPlay,
        subtitle: l10n.shortcutPlayPauseDesc,
        icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
        section: CommandPaletteSection.actions,
        shortcut: 'Space',
        keywords: ['playback', 'resume', 'stop'],
        onSelect: (ctx) => ctx.read<PlayerCubit>().togglePlayPause(),
      ),
      CommandPaletteItem(
        id: 'action_next',
        title: l10n.shortcutNext,
        subtitle: l10n.shortcutNextDesc,
        icon: Icons.skip_next_rounded,
        section: CommandPaletteSection.actions,
        shortcut: 'N',
        keywords: ['forward', 'skip'],
        onSelect: (ctx) => ctx.read<PlayerCubit>().next(),
      ),
      CommandPaletteItem(
        id: 'action_prev',
        title: l10n.shortcutPrevious,
        subtitle: l10n.shortcutPreviousDesc,
        icon: Icons.skip_previous_rounded,
        section: CommandPaletteSection.actions,
        shortcut: 'P',
        keywords: ['back', 'rewind'],
        onSelect: (ctx) => ctx.read<PlayerCubit>().previous(),
      ),
      CommandPaletteItem(
        id: 'action_favorite',
        title: l10n.shortcutFavorite,
        subtitle: l10n.shortcutFavoriteDesc,
        icon:
            isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        section: CommandPaletteSection.actions,
        shortcut: 'F',
        keywords: ['like', 'heart', 'favorite', 'love'],
        onSelect: (ctx) => ctx.read<PlayerCubit>().toggleFavorite(),
      ),
      CommandPaletteItem(
        id: 'action_mute',
        title: l10n.shortcutMute,
        subtitle: l10n.shortcutMuteDesc,
        icon: isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
        section: CommandPaletteSection.actions,
        shortcut: 'M',
        keywords: ['silence', 'volume', 'mute', 'audio'],
        onSelect: (ctx) => ctx.read<PlayerCubit>().toggleMute(),
      ),
      CommandPaletteItem(
        id: 'action_lyrics',
        title: l10n.shortcutLyrics,
        subtitle: l10n.shortcutLyricsDesc,
        icon: Icons.lyrics_rounded,
        section: CommandPaletteSection.actions,
        shortcut: 'L',
        keywords: ['words', 'karaoke', 'synced', 'lyrics'],
        onSelect: (ctx) => ctx.read<PlayerCubit>().toggleLyrics(),
      ),
      CommandPaletteItem(
        id: 'action_shuffle',
        title: l10n.commandPaletteActionShuffle,
        subtitle: l10n.shuffleAll,
        icon: shuffleEnabled ? Icons.shuffle_on_rounded : Icons.shuffle_rounded,
        section: CommandPaletteSection.actions,
        keywords: ['random', 'mix'],
        onSelect: (ctx) => ctx.read<PlayerCubit>().toggleShuffle(),
      ),
      CommandPaletteItem(
        id: 'action_equalizer',
        title: l10n.commandPaletteActionEqualizer,
        subtitle: l10n.equalizerSubtitle,
        icon: Icons.tune_rounded,
        section: CommandPaletteSection.actions,
        keywords: [
          'equalizer',
          'eq',
          'dsp',
          'sound',
          'bands',
          'bass',
          'profile',
          'tone',
        ],
        onSelect: (ctx) => EqualizerSheet.show(ctx),
      ),
      CommandPaletteItem(
        id: 'action_audio_quality',
        title: l10n.commandPaletteActionAudioQuality,
        subtitle: l10n.audioQualityDiagnosticsProHint,
        icon: Icons.high_quality_rounded,
        section: CommandPaletteSection.actions,
        keywords: ['dac', 'bit-perfect', 'khz', 'flac', 'lossless', 'usb'],
        onSelect: (ctx) {
          final song = ctx.read<PlayerCubit>().state.currentSong;
          if (song != null) {
            AudioQualitySheet.show(ctx, song, ctx.palette.accent);
          } else {
            ctx.go('/settings?category=sound');
          }
        },
      ),
      CommandPaletteItem(
        id: 'action_sleep_timer',
        title: l10n.commandPaletteActionSleepTimer,
        subtitle: l10n.sleepTimerSubtitle,
        icon: Icons.bedtime_rounded,
        section: CommandPaletteSection.actions,
        keywords: ['stop', 'countdown', 'auto off'],
        onSelect: (ctx) => SleepTimerSheet.show(ctx),
      ),
      CommandPaletteItem(
        id: 'action_gestures',
        title: l10n.gesturesGuideTitle,
        subtitle: l10n.gesturesGuideSubtitle,
        icon: Icons.gesture_rounded,
        section: CommandPaletteSection.actions,
        keywords: ['touch', 'swipe', 'shortcuts', 'chevrons'],
        onSelect: (ctx) => GesturesSheet.show(ctx),
      ),
      CommandPaletteItem(
        id: 'action_theme',
        title: l10n.commandPaletteActionThemeSwitch,
        subtitle: l10n.appearance,
        icon: Icons.palette_rounded,
        section: CommandPaletteSection.actions,
        keywords: ['theme', 'accent', 'visual density', 'calm', 'dark'],
        onSelect: (ctx) {
          final cubit = ctx.read<SettingsCubit>();
          showThemePickerSheet(ctx, cubit, cubit.state.playerThemeMode);
        },
      ),
      CommandPaletteItem(
        id: 'action_whats_new',
        title: l10n.whatsNewInPulsr,
        subtitle: l10n.whatsNewSubtitle(AppConfig.appVersion),
        icon: Icons.new_releases_rounded,
        section: CommandPaletteSection.actions,
        keywords: ['changelog', 'release', 'update', 'features'],
        onSelect: (ctx) => showWhatsNewSheet(ctx),
      ),
      CommandPaletteItem(
        id: 'action_shortcuts',
        title: l10n.shortcutHelpTitle,
        subtitle: l10n.shortcutHelpSubtitle,
        icon: Icons.keyboard_rounded,
        section: CommandPaletteSection.actions,
        shortcut: '?',
        keywords: ['hotkeys', 'keys', 'desktop'],
        onSelect: (ctx) => ShortcutHelpSheet.show(ctx),
      ),

      // 3. Settings Sections
      CommandPaletteItem(
        id: 'nav_settings',
        title: l10n.openSettings,
        subtitle: l10n.settingsSectionSystemPrivacy,
        icon: Icons.settings_rounded,
        section: CommandPaletteSection.settings,
        keywords: ['settings', 'preferences', 'config', 'options'],
        onSelect: (ctx) => ctx.go('/settings'),
      ),
      CommandPaletteItem(
        id: 'settings_sound',
        title: l10n.settingsSectionSoundPlayback,
        subtitle: l10n.settingsCategoryAudioSubtitle,
        icon: Icons.equalizer_rounded,
        section: CommandPaletteSection.settings,
        keywords: ['dsp', 'gain', 'limiter', 'crossfeed', 'reverb', 'profile'],
        onSelect: (ctx) => ctx.go('/settings?category=sound'),
      ),
      CommandPaletteItem(
        id: 'settings_appearance',
        title: l10n.settingsSectionAppearanceGestures,
        subtitle: l10n.settingsCategoryAppearanceSubtitle,
        icon: Icons.palette_rounded,
        section: CommandPaletteSection.settings,
        keywords: [
          'theme',
          'accent',
          'visual density',
          'calm',
          'amoled',
          'dark'
        ],
        onSelect: (ctx) => ctx.go('/settings?category=look'),
      ),
      CommandPaletteItem(
        id: 'settings_library',
        title: l10n.libraryAndScanning,
        subtitle: l10n.settingsCategoryLibrarySubtitle,
        icon: Icons.folder_copy_rounded,
        section: CommandPaletteSection.settings,
        keywords: ['folders', 'scan', 'rescan', 'auto scan'],
        onSelect: (ctx) => ctx.go('/settings?category=library'),
      ),
      CommandPaletteItem(
        id: 'settings_online',
        title: AppConfig.ytmEnabled
            ? l10n.youtubeMusicAndOnline
            : l10n.networkAndProxy,
        subtitle: l10n.settingsCategoryOnlineSubtitle,
        icon: Icons.cloud_sync_rounded,
        section: CommandPaletteSection.settings,
        keywords: ['streaming', 'ytm', 'offline', 'wifi only'],
        onSelect: (ctx) => ctx.go('/settings?category=network'),
      ),
      CommandPaletteItem(
        id: 'settings_privacy',
        title: l10n.privacyAndData,
        subtitle: l10n.settingsCategoryPrivacySubtitle,
        icon: Icons.security_rounded,
        section: CommandPaletteSection.settings,
        keywords: ['backup', 'restore', 'export', 'cache', 'storage'],
        onSelect: (ctx) => ctx.go('/settings?category=privacy'),
      ),
      CommandPaletteItem(
        id: 'settings_about',
        title: l10n.about,
        subtitle: l10n.settingsCategoryAboutSubtitle(AppConfig.appVersion),
        icon: Icons.info_outline_rounded,
        section: CommandPaletteSection.settings,
        keywords: ['about', 'version', 'build', 'license'],
        onSelect: (ctx) => ctx.go('/settings?category=about'),
      ),
    ];
  }

  /// A context that outlives this sheet.
  ///
  /// The root navigator's context is always mounted and still sits under the
  /// app's providers, theme and Router, so `context.go` / `context.read` /
  /// `showModalBottomSheet` all resolve. The caller context from [show] is the
  /// fallback for hosts that build the sheet without a navigator ancestor.
  BuildContext? _resolveAppContext() {
    final fallback = widget.appContext;
    if (fallback != null && fallback.mounted) return fallback;
    final navigator = Navigator.maybeOf(context, rootNavigator: true);
    final overlayContext = navigator?.overlay?.context;
    if (overlayContext != null && overlayContext.mounted) return overlayContext;
    final navContext = navigator?.context;
    if (navContext != null && navContext.mounted) return navContext;
    return null;
  }
}
