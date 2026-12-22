// lib/core/constants/channels.dart

/// {@category DesignSystem}
/// Centralized platform channel names used across Flutter and native Android plugins.
abstract final class PulsrChannels {
  static const audioEffects = 'com.pulsr.music/audio_effects';
  static const tagEditor = 'com.pulsr.music/tag_editor';
  static const visualizer = 'com.pulsr.music/visualizer';
  static const visualizerStream = 'com.pulsr.music/visualizer_stream';
  static const ringtone = 'com.pulsr.music/ringtone';
  static const scrobbler = 'com.pulsr.music/scrobbler';
  static const ytm = 'com.pulsr.music/ytm';
  static const ytDownload = 'com.pulsr.music/yt_download';
  static const waveform = 'com.pulsr.music/waveform';
  static const proxy = 'com.pulsr.music/proxy';
  static const hiresDac = 'com.pulsr.music/hires_dac';
  static const hiresDacEvents = 'com.pulsr.music/hires_dac_events';
  static const usbExclusive = 'com.pulsr.music/usb_exclusive';
  static const usbExclusiveEvents = 'com.pulsr.music/usb_exclusive_events';
  static const cast = 'com.pulsr.music/cast';
  static const castEvents = 'com.pulsr.music/cast_events';
  static const castSession = 'com.pulsr.music/cast_session';
  static const castSessionEvents = 'com.pulsr.music/cast_session_events';
  static const fileOpener = 'com.pulsr.music/file_opener';
  static const lyrics = 'com.pulsr.music/lyrics';
  static const battery = 'com.pulsr.music/battery_optimization';
  static const roomCorrection = 'com.pulsr.music/room_correction';
  static const roomCorrectionPcm = 'com.pulsr.music/room_correction_pcm';
  static const updater = 'com.pulsr.music/updater';
  static const purity = 'com.pulsr.music/purity';
  static const devicePerformance = 'com.pulsr.music/device_performance';
  static const playbackTile = 'com.pulsr.music/playback_tile';
}

typedef Channels = PulsrChannels;
