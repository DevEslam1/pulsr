part of 'song_info_sheet.dart';

// FIX-M6: Extract audio overrides section into a StatefulWidget caching stores in initState
class _AudioOverridesSection extends StatefulWidget {
  final SongsTableData song;

  const _AudioOverridesSection({required this.song});

  @override
  State<_AudioOverridesSection> createState() => _AudioOverridesSectionState();
}

class _AudioOverridesSectionState extends State<_AudioOverridesSection> {
  late final SongRatingStore _ratingStore;
  late final PerSongEqStore _eqStore;
  late final PerSongVolumeStore _volStore;
  late final BpmOverrideStore _bpmStore;
  List<HeadphoneProfile> _headphoneProfiles = const [];
  Map<String, String> _eqLabelByLower = const {};
  late double _currentSliderVol;

  @override
  void initState() {
    super.initState();
    _ratingStore = getIt.isRegistered<SongRatingStore>()
        ? getIt<SongRatingStore>()
        : SongRatingStore();
    _eqStore = getIt.isRegistered<PerSongEqStore>()
        ? getIt<PerSongEqStore>()
        : PerSongEqStore();
    _volStore = getIt.isRegistered<PerSongVolumeStore>()
        ? getIt<PerSongVolumeStore>()
        : PerSongVolumeStore();
    _bpmStore = BpmOverrideStore();
    try {
      _headphoneProfiles = HeadphoneProfilesRepository().profiles;
    } catch (_) {
      _headphoneProfiles = const [];
    }
    _rebuildEqLabelMap();
    _currentSliderVol = _volStore.getGainDbForTrack(widget.song.id.toString());
    Future.wait([
      _ratingStore.ready,
      _eqStore.ready,
      _volStore.ready,
      _bpmStore.ready,
      HeadphoneProfilesRepository().loadProfiles(),
    ]).then((results) {
      if (mounted) {
        setState(() {
          final loadedProfiles = results[4] as List<HeadphoneProfile>?;
          if (loadedProfiles != null && loadedProfiles.isNotEmpty) {
            _headphoneProfiles = loadedProfiles;
          } else {
            _headphoneProfiles = HeadphoneProfilesRepository().profiles;
          }
          _rebuildEqLabelMap();
          _currentSliderVol =
              _volStore.getGainDbForTrack(widget.song.id.toString());
        });
      }
    }).catchError((_) {
      if (mounted) {
        setState(() {
          _currentSliderVol =
              _volStore.getGainDbForTrack(widget.song.id.toString());
        });
      }
    });
  }

  /// Canonical-name lookup, built once per profile load instead of scanning
  /// hundreds of AutoEq profiles on every rebuild.
  void _rebuildEqLabelMap() {
    final labels = <String, String>{};
    for (final preset in EqPreset.defaultPresets) {
      labels[preset.name.toLowerCase()] = preset.name;
    }
    for (final hp in _headphoneProfiles) {
      labels.putIfAbsent(hp.name.toLowerCase(), () => hp.name);
    }
    _eqLabelByLower = labels;
  }

  Future<void> _showEqPresetPicker(
    BuildContext context,
    PlayerCubit? playerCubit,
    String? currentEq,
  ) async {
    final selection = await PulsrSheetHelper.showPulsrSheet<_EqPresetOption>(
      context: context,
      builder: (_) => _EqPresetPickerSheet(
        currentValue: currentEq,
        presetNames:
            EqPreset.defaultPresets.map((p) => p.name).toList(growable: false),
        autoEqNames:
            _headphoneProfiles.map((p) => p.name).toList(growable: false),
      ),
    );
    if (selection == null || !mounted) return;
    final trackKey = widget.song.id.toString();
    await _eqStore.setPresetForTrack(trackKey, selection.value);
    playerCubit?.setSongEqOverride(widget.song.id, selection.value);
    if (mounted) setState(() {});
  }

  Future<void> _showBpmDialog(
    BuildContext context,
    PlayerCubit? playerCubit,
    double? currentBpm,
  ) async {
    final result = await PulsrDialogHelper.showCustomDialog<String?>(
      context,
      builder: (_) => _BpmOverrideDialog(currentBpm: currentBpm),
    );
    // null indicates cancellation / dialog dismissal; no state or store changes.
    if (result == null || !context.mounted) return;

    // Empty string indicates clearing the BPM override; non-empty persists new BPM.
    if (result.isEmpty) {
      if (currentBpm != null) {
        await _clearBpmChoice(context, playerCubit);
      }
    } else {
      await _persistBpmChoice(context, playerCubit, result);
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _clearBpmChoice(
    BuildContext context,
    PlayerCubit? playerCubit,
  ) async {
    await _bpmStore.setBpmForTrack(widget.song.id.toString(), null);
    await playerCubit?.setTrackBpm(widget.song, null);
    if (context.mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.bpmCleared)),
      );
    }
  }

  Future<void> _persistBpmChoice(
    BuildContext context,
    PlayerCubit? playerCubit,
    String raw,
  ) async {
    final bpm = double.tryParse(raw);
    if (bpm == null ||
        !bpm.isFinite ||
        bpm < BpmOverrideStore.minBpm ||
        bpm > BpmOverrideStore.maxBpm) {
      return;
    }
    await _bpmStore.setBpmForTrack(widget.song.id.toString(), bpm);
    await playerCubit?.setTrackBpm(widget.song, bpm);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final trackKey = widget.song.id.toString();
    PlayerCubit? playerCubit;
    try {
      playerCubit = context.read<PlayerCubit>();
    } catch (e, st) {
      ErrorLogger.log('SongInfoSheet reading PlayerCubit for rating failed',
          error: e, stackTrace: st, category: 'SongInfoSheet');
    }

    final currentRating = _ratingStore.getRating(trackKey);
    final currentEq = _eqStore.getPresetForTrack(trackKey);
    final currentBpm = _bpmStore.getBpmForTrack(trackKey);
    final currentEqLabel = currentEq == null
        ? context.l10n.defaultGlobalEq
        : (_eqLabelByLower[currentEq.toLowerCase()] ?? currentEq);

    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: AppRadii.r16All,
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rating Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.trackRating,
                style: TextStyle(
                  fontSize: AppFontSize.label,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (index) {
                  final starNum = index + 1;
                  final isFilled = starNum <= currentRating;
                  return Semantics(
                    button: true,
                    selected: isFilled,
                    label: '${context.l10n.trackRating} $starNum / 5',
                    child: GestureDetector(
                      onTap: () async {
                        final newRating =
                            currentRating == starNum ? 0 : starNum;
                        await _ratingStore.setRating(trackKey, newRating);
                        playerCubit?.setSongRating(widget.song.id, newRating);
                        if (mounted) setState(() {});
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s2),
                        child: Icon(
                          isFilled
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 22,
                          color: isFilled ? p.warning : p.textTertiary,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s10),
          Divider(color: p.hairline, height: 1),
          const SizedBox(height: AppSpacing.xs),

          // Per-Track EQ Preset Override
          Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  context.l10n.trackEqOverride,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppFontSize.label,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Semantics(
                  button: true,
                  label: '${context.l10n.trackEqOverride}: $currentEqLabel',
                  child: InkWell(
                    onTap: () =>
                        _showEqPresetPicker(context, playerCubit, currentEq),
                    borderRadius: AppRadii.r8All,
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.s6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Flexible(
                            child: Text(
                              currentEqLabel,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                color: currentEq != null
                                    ? p.accent
                                    : p.textPrimary,
                                fontSize: AppFontSize.label,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(Icons.arrow_drop_down, color: p.accent),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Divider(color: p.hairline, height: 1),
          const SizedBox(height: AppSpacing.xs),

          // Per-Track Volume Offset (isolated so drags don't rebuild the
          // whole overrides section).
          _TrackVolumeOffsetRow(
            songId: widget.song.id,
            trackKey: trackKey,
            initialValue: _currentSliderVol,
            volumeStore: _volStore,
            playerCubit: playerCubit,
          ),
          const SizedBox(height: AppSpacing.xs),
          Divider(color: p.hairline, height: 1),
          const SizedBox(height: AppSpacing.xs),

          // Per-Track BPM (feeds BPM-synced crossfade)
          InkWell(
            onTap: () => _showBpmDialog(context, playerCubit, currentBpm),
            borderRadius: AppRadii.r8All,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.trackBpm,
                    style: TextStyle(
                      fontSize: AppFontSize.label,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        currentBpm == null
                            ? context.l10n.browseNotSet
                            : '${currentBpm.toStringAsFixed(0)} BPM',
                        style: TextStyle(
                          fontSize: AppFontSize.label,
                          fontWeight: FontWeight.w700,
                          color:
                              currentBpm == null ? p.textSecondary : p.accent,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Icon(Icons.edit_rounded, size: 14, color: p.textTertiary),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackVolumeOffsetRow extends StatefulWidget {
  const _TrackVolumeOffsetRow({
    required this.songId,
    required this.trackKey,
    required this.initialValue,
    required this.volumeStore,
    required this.playerCubit,
  });

  final int songId;
  final String trackKey;
  final double initialValue;
  final PerSongVolumeStore volumeStore;
  final PlayerCubit? playerCubit;

  @override
  State<_TrackVolumeOffsetRow> createState() => _TrackVolumeOffsetRowState();
}

class _TrackVolumeOffsetRowState extends State<_TrackVolumeOffsetRow> {
  late double _value = widget.initialValue.clamp(-12.0, 6.0);

  @override
  void didUpdateWidget(covariant _TrackVolumeOffsetRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue) {
      _value = widget.initialValue.clamp(-12.0, 6.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              context.l10n.trackVolumeOffset,
              style: TextStyle(
                fontSize: AppFontSize.label,
                fontWeight: FontWeight.w700,
                color: p.textSecondary,
              ),
            ),
            Text(
              _value.abs() < 0.1
                  ? '0.0 dB'
                  : '${_value > 0 ? '+' : ''}${_value.toStringAsFixed(1)} dB',
              style: TextStyle(
                fontSize: AppFontSize.label,
                fontWeight: FontWeight.w700,
                color: _value.abs() < 0.1 ? p.textSecondary : p.accent,
              ),
            ),
          ],
        ),
        PulsrSlider(
          value: _value,
          min: -12.0,
          max: 6.0,
          divisions: 36,
          semanticLabel: context.l10n.trackVolumeOffset,
          onChanged: (val) {
            setState(() {
              _value = val;
            });
          },
          onChangeEnd: (val) async {
            final clamped = val.abs() < 0.2 ? 0.0 : val;
            setState(() {
              _value = clamped;
            });
            await widget.volumeStore
                .setGainDbForTrack(widget.trackKey, clamped);
            widget.playerCubit?.setSongVolumeOverride(widget.songId, clamped);
          },
        ),
      ],
    );
  }
}

class _EqPresetOption {
  const _EqPresetOption(this.value, this.label, {this.isAutoEq = false});

  final String? value;
  final String label;
  final bool isAutoEq;
}

class _EqPresetPickerSheet extends StatefulWidget {
  const _EqPresetPickerSheet({
    required this.currentValue,
    required this.presetNames,
    required this.autoEqNames,
  });

  final String? currentValue;
  final List<String> presetNames;
  final List<String> autoEqNames;

  @override
  State<_EqPresetPickerSheet> createState() => _EqPresetPickerSheetState();
}

class _EqPresetPickerSheetState extends State<_EqPresetPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  late final List<_EqPresetOption> _allOptions;
  String _query = '';

  @override
  void initState() {
    super.initState();
    final seen = <String>{};
    final options = <_EqPresetOption>[];
    for (final name in widget.presetNames) {
      if (seen.add(name.toLowerCase())) {
        options.add(_EqPresetOption(name, name));
      }
    }
    for (final name in widget.autoEqNames) {
      if (seen.add(name.toLowerCase())) {
        options.add(_EqPresetOption(name, name, isAutoEq: true));
      }
    }
    _allOptions = options;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l10n = context.l10n;
    final allOptions = <_EqPresetOption>[
      _EqPresetOption(null, l10n.defaultGlobalEq),
      ..._allOptions,
    ];
    final query = _query.trim().toLowerCase();
    final visible = query.isEmpty
        ? allOptions
        : allOptions
            .where((option) => option.label.toLowerCase().contains(query))
            .toList();
    final screenHeight = MediaQuery.sizeOf(context).height;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final listHeight = ((screenHeight - keyboardInset) * 0.55)
        .clamp(180.0, 460.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.s20, AppSpacing.s10, AppSpacing.s20, 0),
          child: Text(
            l10n.trackEqOverride,
            style: TextStyle(
              fontSize: AppFontSize.title,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.s20, AppSpacing.sm, AppSpacing.s20, AppSpacing.xs),
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _query = value;
              });
            },
            style: TextStyle(color: p.textPrimary),
            decoration: InputDecoration(
              hintText: l10n.search,
              hintStyle: TextStyle(color: p.textTertiary),
              prefixIcon:
                  Icon(Icons.search_rounded, size: 20, color: p.textTertiary),
              filled: true,
              fillColor: p.surfaceContainerHigh.withValues(alpha: 0.5),
              border: OutlineInputBorder(
                borderRadius: AppRadii.r12All,
                borderSide: BorderSide(color: p.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppRadii.r12All,
                borderSide: BorderSide(color: p.hairline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: AppRadii.r12All,
                borderSide: BorderSide(color: p.accent, width: 1.5),
              ),
            ),
          ),
        ),
        SizedBox(
          height: listHeight,
          child: visible.isEmpty
              ? Center(
                  child: Text(
                    l10n.noResultsFor(_query),
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: AppFontSize.bodySmall,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final option = visible[index];
                    final selected = option.value == widget.currentValue;
                    return InkWell(
                      onTap: () => Navigator.of(context).pop(option),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s20,
                          vertical: AppSpacing.s14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                option.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected ? p.accent : p.textPrimary,
                                  fontSize: AppFontSize.bodySmall,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (option.isAutoEq) ...[
                              const SizedBox(width: AppSpacing.xs),
                              Text(
                                context.l10n.autoEqLabel,
                                style: TextStyle(
                                  color: p.textTertiary,
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (selected) ...[
                              const SizedBox(width: AppSpacing.xs),
                              Icon(Icons.check_rounded,
                                  size: 18, color: p.accent),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }
}
