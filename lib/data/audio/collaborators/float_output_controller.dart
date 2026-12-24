import 'package:just_audio/just_audio.dart';
import '../../../core/utils/error_logger.dart';

/// Pushes the 24/32-bit float DSP-path preference to every playback player.
///
/// Defaults ON so hi-res sources are never truncated to 16-bit. Each
/// [AudioPlayer.dspSetFloatOutput] call is best-effort — a player or platform
/// that cannot honour float output keeps the 16-bit path, and this function
/// never throws so a fan-out failure can never interrupt playback.
Future<void> pushFloatOutputToPlayers(
  bool enabled,
  Iterable<AudioPlayer> players,
) async {
  for (final player in players) {
    try {
      await player.dspSetFloatOutput(enabled);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to push float output ($enabled) to player; falling back to 16-bit path',
        error: e,
        stackTrace: st,
        category: 'FloatOutputController',
      );
    }
  }
}
