import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/core/constants/channels.dart';
import 'package:pulsr/core/constants/prefs_keys.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/features/player/presentation/widgets/channel_manager_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const eqChannel = MethodChannel(PulsrChannels.audioEffects);

  Widget wrap(Widget child) => MaterialApp(
        theme: AuraTheme.darkTheme,
        home: Scaffold(body: child),
      );

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrefsKeys.channelManagerEnabled: false,
      PrefsKeys.channelManagerChannelCount: 2,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(eqChannel, (call) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(eqChannel, null);
  });

  testWidgets('renders title, toggles enabled, changes count, and resets',
      (tester) async {
    await tester.pumpWidget(wrap(const ChannelManagerSheet()));
    await tester.pumpAndSettle();

    expect(find.text('Channel Manager'), findsOneWidget);
    expect(find.text('Channels: 2'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, '6'));
    await tester.pumpAndSettle();
    expect(find.text('Channels: 6'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(PrefsKeys.channelManagerEnabled), isTrue);
    expect(prefs.getInt(PrefsKeys.channelManagerChannelCount), 6);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('Channels: 2'), findsOneWidget);
    expect(prefs.getBool(PrefsKeys.channelManagerEnabled), isFalse);
    expect(prefs.getInt(PrefsKeys.channelManagerChannelCount), 2);
  });
}
