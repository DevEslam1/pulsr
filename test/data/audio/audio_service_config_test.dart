import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/data/audio/audio_handler.dart';

void main() {
  group('PulsrAudioHandler.buildAudioServiceConfig', () {
    test(
        'default keepOnPause=true satisfies AudioServiceConfig foreground invariant',
        () {
      final config = PulsrAudioHandler.buildAudioServiceConfig(
        channelName: 'Pulsr Audio Playback',
        channelDesc: 'Playback controls',
        keepOnPause: true,
      );

      expect(config.androidStopForegroundOnPause, isFalse);
      expect(config.androidNotificationOngoing, isFalse);
      expect(
        !config.androidNotificationOngoing ||
            config.androidStopForegroundOnPause,
        isTrue,
      );
      expect(config.androidNotificationChannelId, 'com.pulsr.music.audio');
    });

    test('keepOnPause=false stops foreground on pause and allows swipe dismiss',
        () {
      final config = PulsrAudioHandler.buildAudioServiceConfig(
        channelName: 'Pulsr Audio Playback',
        channelDesc: 'Playback controls',
        keepOnPause: false,
      );

      expect(config.androidStopForegroundOnPause, isTrue);
      expect(config.androidNotificationOngoing, isFalse);
      expect(
        !config.androidNotificationOngoing ||
            config.androidStopForegroundOnPause,
        isTrue,
      );
    });
  });
}
