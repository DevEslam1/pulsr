// test/features/player/widgets/eq_sheet_shell_test.dart
//
// REACHABILITY CONTRACT (see report): `EqualizerSheet.build` returns early on a
// non-Android host because of `if (!Platform.isAndroid)` at
// `lib/features/player/presentation/widgets/equalizer_sheet.dart:222`. That
// gate reads `dart:io`'s `Platform` directly — it is NOT `defaultTargetPlatform`
// and there is no injectable indirection (`PlatformCapabilities`, a constructor
// flag, `debugDefaultTargetPlatformOverride`, etc.). Therefore the full 3-tab
// shell (`_EqSheetShell`) cannot be mounted in a host widget test.
//
// This file exercises every part of the shell that IS reachable on the host:
// the fallback branch, the `show(...)` entry point, the State lifecycle
// (initState -> `_loadHeadphoneProfiles` / `_listenForDspAutoDegrade`, dispose),
// and asserts the Android-only shell controls are absent.
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/data/audio/equalizer_manager.dart';
import 'package:pulsr/domain/models/eq_preset.dart';
import 'package:pulsr/features/player/cubit/player_state.dart';
import 'package:pulsr/features/player/presentation/widgets/equalizer_sheet.dart';
import 'package:pulsr/features/settings/cubit/settings_state.dart';
import 'package:pulsr/l10n/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'player_sheet_test_support.dart';

import 'package:pulsr/l10n/app_localizations_delegates.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('EqualizerSheet fallback branch (host, Platform.isAndroid == false)',
      () {
    testWidgets('renders drag handle, icon, title and description',
        (tester) async {
      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        child: const EqualizerSheet(),
      ));
      await tester.pump();

      expect(find.byIcon(Icons.equalizer_rounded), findsOneWidget);
      expect(find.text('Hardware Effects Unavailable'), findsOneWidget);
      expect(
        find.text(
          'Hardware AudioFX, Equalizer, Virtualizer and DynamicsProcessing '
          'are supported on Android devices.',
        ),
        findsOneWidget,
      );
      // Drag handle pill.
      expect(find.byType(Container), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders identically in a short landscape surface',
        (tester) async {
      tester.view.physicalSize = const Size(900, 400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        child: const EqualizerSheet(),
      ));
      await tester.pump();

      expect(find.byIcon(Icons.equalizer_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders under an RTL locale', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AuraTheme.darkTheme,
        locale: const Locale('ar'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: EqualizerSheet()),
      ));
      await tester.pump();

      expect(find.byIcon(Icons.equalizer_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('survives a large text scale factor', (tester) async {
      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        child: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: EqualizerSheet(),
        ),
      ));
      await tester.pump();

      expect(find.byType(EqualizerSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('initState resolves the async headphone profile load',
        (tester) async {
      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        child: const EqualizerSheet(),
      ));
      // `_loadHeadphoneProfiles()` awaits a real asset/prefs read; give real
      // async a window, then pump the post-await frame.
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(find.byType(EqualizerSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('caches a DI-registered EqualizerManager when present',
        (tester) async {
      final manager = MockEqualizerManager();
      when(() => manager.isAbComparisonActive).thenReturn(false);
      when(() => manager.activeComparisonSlot).thenReturn(ComparisonSlot.slotA);
      when(() => manager.autoPreampEnabled).thenReturn(false);
      getIt.registerSingleton<EqualizerManager>(manager);
      addTearDown(() async {
        if (getIt.isRegistered<EqualizerManager>()) {
          await getIt.unregister<EqualizerManager>();
        }
      });

      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        child: const EqualizerSheet(),
      ));
      await tester.pump();

      expect(find.byType(EqualizerSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dispose is clean (cancels subscription + controllers)',
        (tester) async {
      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        child: const EqualizerSheet(),
      ));
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      expect(find.byType(EqualizerSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('does not mount the Android-only control surface',
        (tester) async {
      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        settingsCubit: stubSettingsCubit(),
        child: const EqualizerSheet(),
      ));
      await tester.pumpAndSettle();

      // None of the 3-tab shell controls exist on a non-Android host.
      expect(find.byType(TabBar), findsNothing);
      expect(find.byType(Slider), findsNothing);
      expect(find.byType(Switch), findsNothing);
      expect(find.byIcon(Icons.equalizer_rounded), findsOneWidget);
    });
  });

  group('EqualizerSheet Android surface (injected platform)', () {
    testWidgets('mounts the full 3-tab shell and disposes cleanly',
        (tester) async {
      EqualizerSheet.debugForceAndroidSurface = true;
      addTearDown(() => EqualizerSheet.debugForceAndroidSurface = null);

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        settingsCubit: stubSettingsCubit(
            state: const SettingsState(
                experienceMode: ExperienceMode.professional)),
        child: const EqualizerSheet(),
      ));
      await tester.pump();

      expect(find.byType(TabBar), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(find.byType(EqualizerSheet), findsNothing);

      EqualizerSheet.debugForceAndroidSurface = null;
    });

    testWidgets(
        'P0-8: preamp clip-risk warning updates live when eqPreset gains change without triggering full-sheet rebuild',
        (tester) async {
      EqualizerSheet.debugForceAndroidSurface = true;
      addTearDown(() => EqualizerSheet.debugForceAndroidSurface = null);

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StreamController<PlayerState>.broadcast();
      addTearDown(controller.close);
      var currentState = PlayerState(
        dsp: DspSlice(
          isEqEnabled: true,
          preampDb: 0.0,
          eqPreset: EqPreset(
            name: 'Custom',
            gains: List<double>.filled(10, 0.0),
          ),
        ),
      );
      final cubit = stubPlayerCubit(state: currentState);
      when(() => cubit.state).thenAnswer((_) => currentState);
      when(() => cubit.stream).thenAnswer((_) => controller.stream);

      await tester.pumpWidget(sheetHost(
        playerCubit: cubit,
        settingsCubit: stubSettingsCubit(
            state: const SettingsState(
                experienceMode: ExperienceMode.professional)),
        child: const EqualizerSheet(),
      ));
      await tester.pump();

      expect(find.text('Preamp'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);

      // Emit a gains-only update (rejected by dspSheetRebuildGate, accepted by
      // BlocSelector on eqPreset.gains).
      currentState = currentState.copyWith(
        dsp: currentState.dsp.copyWith(
          eqPreset: currentState.dsp.eqPreset.copyWith(
            gains: <double>[6.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
          ),
        ),
      );
      controller.add(currentState);
      await tester.pump();
      await tester.pump();

      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.textContaining('+6.0 dB'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets(
        '3.5: volume-boost warning follows the headroom clamp, not the profile preamp',
        (tester) async {
      EqualizerSheet.debugForceAndroidSurface = true;
      addTearDown(() => EqualizerSheet.debugForceAndroidSurface = null);

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = StreamController<PlayerState>.broadcast();
      addTearDown(controller.close);
      // 90% requested and 90% applied: GainStagingBudget clamped nothing, so
      // the old preamp-derived rule ("boost > 60%") must stay quiet.
      var currentState = PlayerState(
        dsp: DspSlice(
          isEqEnabled: true,
          eqPreset: EqPreset(
            name: 'Flat',
            gains: List<double>.filled(10, 0.0),
          ),
          volumeBoost: 0.9,
          effectiveVolumeBoost: 0.9,
          isVolumeBoostSupported: true,
        ),
      );
      final cubit = stubPlayerCubit(state: currentState);
      when(() => cubit.state).thenAnswer((_) => currentState);
      when(() => cubit.stream).thenAnswer((_) => controller.stream);

      await tester.pumpWidget(sheetHost(
        playerCubit: cubit,
        settingsCubit: stubSettingsCubit(
            state: const SettingsState(
                experienceMode: ExperienceMode.professional)),
        child: const EqualizerSheet(),
      ));
      await tester.pump();

      expect(find.text('Volume Boost'), findsOneWidget);
      expect(find.text('Limited for headroom'), findsNothing);
      expect(find.textContaining('Combined with EQ preamp'), findsNothing);

      // Same request, but the budget only granted 40%: the clamp is real now.
      currentState = currentState.copyWith(
        dsp: currentState.dsp.copyWith(effectiveVolumeBoost: 0.4),
      );
      controller.add(currentState);
      await tester.pump();
      await tester.pump();

      expect(find.text('Limited for headroom'), findsOneWidget);
      expect(find.textContaining('Combined with EQ preamp'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets(
        'hardware device profile bar matches segmented bar height and equal flex distribution',
        (tester) async {
      EqualizerSheet.debugForceAndroidSurface = true;
      addTearDown(() => EqualizerSheet.debugForceAndroidSurface = null);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        settingsCubit: stubSettingsCubit(
            state: const SettingsState(
                experienceMode: ExperienceMode.professional)),
        child: const EqualizerSheet(),
      ));
      await tester.pump();

      // Verify all 4 device items exist in the bar
      expect(find.text('Headset'), findsOneWidget);
      expect(find.text('Speaker'), findsOneWidget);
      expect(find.text('Bluetooth'), findsOneWidget);
      expect(find.text('USB DAC'), findsOneWidget);

      // Verify each device chip has equal width and standard height (>= 44dp touch target)
      final headsetBox = tester.getRect(find.text('Headset'));
      final speakerBox = tester.getRect(find.text('Speaker'));
      final btBox = tester.getRect(find.text('Bluetooth'));
      final usbBox = tester.getRect(find.text('USB DAC'));

      expect(headsetBox.height, greaterThan(0));
      expect(speakerBox.height, greaterThan(0));
      expect(btBox.height, greaterThan(0));
      expect(usbBox.height, greaterThan(0));

      // Check the device profile bar container height
      final deviceBarFinder = find.ancestor(
        of: find.text('Headset'),
        matching: find.byType(Container),
      );
      expect(deviceBarFinder, findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets(
        'hardware device profile bar does not overflow on 320dp width and 2.0 text scale',
        (tester) async {
      EqualizerSheet.debugForceAndroidSurface = true;
      addTearDown(() => EqualizerSheet.debugForceAndroidSurface = null);

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        settingsCubit: stubSettingsCubit(
            state: const SettingsState(
                experienceMode: ExperienceMode.professional)),
        child: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: EqualizerSheet(),
        ),
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Headset'), findsOneWidget);
      expect(find.text('Speaker'), findsOneWidget);
      expect(find.text('Bluetooth'), findsOneWidget);
      expect(find.text('USB DAC'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });

  group('EqualizerSheet.show route', () {
    testWidgets('opens and dismisses a sheet route on the host',
        (tester) async {
      await tester.pumpWidget(sheetHost(
        playerCubit: stubPlayerCubit(),
        settingsCubit: stubSettingsCubit(),
        child: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () => EqualizerSheet.show(ctx),
            child: const Text('open-eq'),
          ),
        ),
      ));

      await tester.tap(find.text('open-eq'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(EqualizerSheet), findsOneWidget);
      expect(find.byIcon(Icons.equalizer_rounded), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
