// lib/features/settings/presentation/widgets/scrobbler_settings_modal.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/services/scrobbler_service.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../core/utils/l10n_extensions.dart';

import '../../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../../core/widgets/pulsr_switch.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';

void showScrobblerSettingsModal(BuildContext context) {
  PulsrSheetHelper.showPulsrSheet<void>(
    context: context,
    builder: (ctx) => const ScrobblerConfigSheet(),
  );
}

class ScrobblerConfigSheet extends StatefulWidget {
  const ScrobblerConfigSheet({super.key});

  @override
  State<ScrobblerConfigSheet> createState() => _ScrobblerConfigSheetState();
}

class _ScrobblerConfigSheetState extends State<ScrobblerConfigSheet> {
  bool _listenBrainzEnabled = false;
  final _listenBrainzTokenController = TextEditingController();
  bool _obscureListenBrainzToken = true;

  bool _lastFmEnabled = false;
  final _lastFmApiKeyController = TextEditingController();
  final _lastFmSecretController = TextEditingController();
  final _lastFmSessionKeyController = TextEditingController();
  bool _obscureLastFmApiKey = true;
  bool _obscureLastFmSecret = true;
  bool _obscureLastFmSessionKey = true;

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadScrobblerPrefs();
  }

  @override
  void dispose() {
    _listenBrainzTokenController.dispose();
    _lastFmApiKeyController.dispose();
    _lastFmSecretController.dispose();
    _lastFmSessionKeyController.dispose();
    super.dispose();
  }

  Future<String> _getSecureOrMigrate(
    SharedPreferences prefs,
    FlutterSecureStorage secureStorage,
    String secureKey,
    String legacyKey,
  ) async {
    try {
      final val = await secureStorage.read(key: secureKey);
      if (val != null && val.isNotEmpty) {
        try {
          await prefs.remove(legacyKey);
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to remove legacy scrobbler credential $legacyKey',
            error: e,
            stackTrace: st,
            category: 'Scrobbler',
          );
        }
        return val;
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to read scrobbler credential $secureKey from secure storage',
        error: e,
        stackTrace: st,
        category: 'Scrobbler',
      );
    }
    try {
      final legacyVal = prefs.getString(legacyKey)?.trim();
      if (legacyVal != null && legacyVal.isNotEmpty) {
        try {
          await secureStorage.write(key: secureKey, value: legacyVal);
          final verifyVal = await secureStorage.read(key: secureKey);
          if (verifyVal == legacyVal) {
            await prefs.remove(legacyKey);
          }
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to migrate legacy scrobbler credential $legacyKey to secure storage',
            error: e,
            stackTrace: st,
            category: 'Scrobbler',
          );
        }
        return legacyVal;
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to read legacy scrobbler credential $legacyKey',
        error: e,
        stackTrace: st,
        category: 'Scrobbler',
      );
    }
    return '';
  }

  Future<void> _loadScrobblerPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final secureStorage = getIt<FlutterSecureStorage>();
    final lbToken = await _getSecureOrMigrate(
      prefs,
      secureStorage,
      ScrobblerService.keyListenBrainzTokenSecure,
      ScrobblerService.keyListenBrainzToken,
    );
    final lastFmKey = await _getSecureOrMigrate(
      prefs,
      secureStorage,
      ScrobblerService.keyLastFmApiKeySecure,
      ScrobblerService.keyLastFmApiKey,
    );
    final lastFmSec = await _getSecureOrMigrate(
      prefs,
      secureStorage,
      ScrobblerService.keyLastFmSecretSecure,
      ScrobblerService.keyLastFmSecret,
    );
    final lastFmSession = await _getSecureOrMigrate(
      prefs,
      secureStorage,
      ScrobblerService.keyLastFmSessionKeySecure,
      ScrobblerService.keyLastFmSessionKey,
    );
    if (!mounted) return;
    setState(() {
      _listenBrainzEnabled =
          prefs.getBool(ScrobblerService.keyListenBrainzEnabled) ?? false;
      _listenBrainzTokenController.text = lbToken;

      _lastFmEnabled =
          prefs.getBool(ScrobblerService.keyLastFmEnabled) ?? false;
      _lastFmApiKeyController.text = lastFmKey;
      _lastFmSecretController.text = lastFmSec;
      _lastFmSessionKeyController.text = lastFmSession;
      _isLoading = false;
    });
  }

  Future<void> _saveScrobblerPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final secureStorage = getIt<FlutterSecureStorage>();
    await prefs.setBool(
        ScrobblerService.keyListenBrainzEnabled, _listenBrainzEnabled);
    final lbToken = _listenBrainzTokenController.text.trim();
    if (lbToken.isNotEmpty) {
      await secureStorage.write(
          key: ScrobblerService.keyListenBrainzTokenSecure, value: lbToken);
      await prefs.remove(ScrobblerService.keyListenBrainzToken);
    } else {
      await secureStorage.delete(
          key: ScrobblerService.keyListenBrainzTokenSecure);
      await prefs.remove(ScrobblerService.keyListenBrainzToken);
    }

    await prefs.setBool(ScrobblerService.keyLastFmEnabled, _lastFmEnabled);
    final lKey = _lastFmApiKeyController.text.trim();
    final lSec = _lastFmSecretController.text.trim();
    final lSession = _lastFmSessionKeyController.text.trim();

    if (lKey.isNotEmpty) {
      await secureStorage.write(
          key: ScrobblerService.keyLastFmApiKeySecure, value: lKey);
      await prefs.remove(ScrobblerService.keyLastFmApiKey);
    } else {
      await secureStorage.delete(key: ScrobblerService.keyLastFmApiKeySecure);
      await prefs.remove(ScrobblerService.keyLastFmApiKey);
    }

    if (lSec.isNotEmpty) {
      await secureStorage.write(
          key: ScrobblerService.keyLastFmSecretSecure, value: lSec);
      await prefs.remove(ScrobblerService.keyLastFmSecret);
    } else {
      await secureStorage.delete(key: ScrobblerService.keyLastFmSecretSecure);
      await prefs.remove(ScrobblerService.keyLastFmSecret);
    }

    if (lSession.isNotEmpty) {
      await secureStorage.write(
          key: ScrobblerService.keyLastFmSessionKeySecure, value: lSession);
      await prefs.remove(ScrobblerService.keyLastFmSessionKey);
    } else {
      await secureStorage.delete(
          key: ScrobblerService.keyLastFmSessionKeySecure);
      await prefs.remove(ScrobblerService.keyLastFmSessionKey);
    }

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.scrobblerSaved)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.s20),
        child: SkeletonShimmer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SkeletonLine(width: 180, height: 20),
              SizedBox(height: AppSpacing.md),
              SkeletonBox(height: 64, radius: AppRadii.r14),
              SizedBox(height: AppSpacing.sm),
              SkeletonBox(height: 64, radius: AppRadii.r14),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpacing.s20,
        end: AppSpacing.s20,
        top: AppSpacing.lg,
        bottom: AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.equalizer_rounded, color: p.accent, size: 24),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  context.l10n.scrobblerSettings,
                  style: TextStyle(
                      color: p.textPrimary,
                      fontSize: AppFontSize.title,
                      fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              context.l10n.listenBrainzRestScrobbler,
              style: TextStyle(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: AppFontSize.body),
            ),
            PulsrSwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.l10n.enableListenBrainz,
                  style: TextStyle(
                      color: p.textPrimary, fontSize: AppFontSize.body)),
              value: _listenBrainzEnabled,
              onChanged: (val) => setState(() => _listenBrainzEnabled = val),
            ),
            if (_listenBrainzEnabled) ...[
              TextField(
                controller: _listenBrainzTokenController,
                obscureText: _obscureListenBrainzToken,
                enableSuggestions: false,
                autocorrect: false,
                style: TextStyle(
                    color: p.textPrimary, fontSize: AppFontSize.bodySmall),
                decoration: InputDecoration(
                  labelText: context.l10n.userToken,
                  hintText: context.l10n.enterListenBrainzUserToken,
                  labelStyle: TextStyle(color: p.textSecondary),
                  border: OutlineInputBorder(borderRadius: AppRadii.r12All),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureListenBrainzToken
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      color: p.textSecondary,
                      size: 20,
                    ),
                    tooltip: _obscureListenBrainzToken
                        ? context.l10n.showPassword
                        : context.l10n.hidePassword,
                    onPressed: () => setState(() =>
                        _obscureListenBrainzToken = !_obscureListenBrainzToken),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s20),
            Divider(color: p.hairline),
            const SizedBox(height: AppSpacing.sm),
            Text(
              context.l10n.lastFmRestScrobbler,
              style: TextStyle(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: AppFontSize.body),
            ),
            PulsrSwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.l10n.enableLastFmDirectScrobbling,
                  style: TextStyle(
                      color: p.textPrimary, fontSize: AppFontSize.body)),
              value: _lastFmEnabled,
              onChanged: (val) => setState(() => _lastFmEnabled = val),
            ),
            if (_lastFmEnabled) ...[
              TextField(
                controller: _lastFmApiKeyController,
                obscureText: _obscureLastFmApiKey,
                enableSuggestions: false,
                autocorrect: false,
                style: TextStyle(
                    color: p.textPrimary, fontSize: AppFontSize.bodySmall),
                decoration: InputDecoration(
                  labelText: context.l10n.lastFmApiKey,
                  labelStyle: TextStyle(color: p.textSecondary),
                  border: OutlineInputBorder(borderRadius: AppRadii.r12All),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureLastFmApiKey
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      color: p.textSecondary,
                      size: 20,
                    ),
                    tooltip: _obscureLastFmApiKey
                        ? context.l10n.showPassword
                        : context.l10n.hidePassword,
                    onPressed: () => setState(
                        () => _obscureLastFmApiKey = !_obscureLastFmApiKey),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s10),
              TextField(
                controller: _lastFmSecretController,
                obscureText: _obscureLastFmSecret,
                enableSuggestions: false,
                autocorrect: false,
                style: TextStyle(
                    color: p.textPrimary, fontSize: AppFontSize.bodySmall),
                decoration: InputDecoration(
                  labelText: context.l10n.lastFmSharedSecret,
                  labelStyle: TextStyle(color: p.textSecondary),
                  border: OutlineInputBorder(borderRadius: AppRadii.r12All),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureLastFmSecret
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      color: p.textSecondary,
                      size: 20,
                    ),
                    tooltip: _obscureLastFmSecret
                        ? context.l10n.showPassword
                        : context.l10n.hidePassword,
                    onPressed: () => setState(
                        () => _obscureLastFmSecret = !_obscureLastFmSecret),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s10),
              TextField(
                controller: _lastFmSessionKeyController,
                obscureText: _obscureLastFmSessionKey,
                enableSuggestions: false,
                autocorrect: false,
                style: TextStyle(
                    color: p.textPrimary, fontSize: AppFontSize.bodySmall),
                decoration: InputDecoration(
                  labelText: context.l10n.lastFmSessionKey,
                  labelStyle: TextStyle(color: p.textSecondary),
                  border: OutlineInputBorder(borderRadius: AppRadii.r12All),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureLastFmSessionKey
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      color: p.textSecondary,
                      size: 20,
                    ),
                    tooltip: _obscureLastFmSessionKey
                        ? context.l10n.showPassword
                        : context.l10n.hidePassword,
                    onPressed: () => setState(() =>
                        _obscureLastFmSessionKey = !_obscureLastFmSessionKey),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  shape: RoundedRectangleBorder(borderRadius: AppRadii.r14All),
                ),
                onPressed: _saveScrobblerPrefs,
                child: Text(context.l10n.saveSettings,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: p.onAccent)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
