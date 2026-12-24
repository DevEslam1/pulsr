// lib/data/audio/collaborators/playback_state_coordinator.dart
import 'dart:async';

import 'package:rxdart/rxdart.dart';

import '../../../core/utils/error_logger.dart';

/// Coordinates position stream broadcasting (dual-rate), debounced state persistence,
/// and AudioService PlaybackState updates.
class PlaybackStateCoordinator {
  final Future<void> Function() onSavePositionRequested;
  final Duration saveInterval;
  final int minDeltaMs;

  final BehaviorSubject<Duration> _positionSubject =
      BehaviorSubject.seeded(Duration.zero);
  final PublishSubject<Duration> _highRatePositionSubject =
      PublishSubject<Duration>();

  int _lastStandardPositionEmitMs = 0;
  int _lastHighRatePositionEmitMs = 0;

  bool _positionDirty = false;

  /// Guards against overlapping persist calls: a slow save (longer than the
  /// periodic tick, or a manual [triggerSaveIfDirty]) must not start a
  /// second write while the first is still in flight.
  bool _saveInFlight = false;
  Timer? _saveTimer;
  bool _disposed = false;

  /// BUG-02/21: last position actually persisted, so a paused/unchanged
  /// position does not keep dirtying the coordinator every tick.
  Duration _lastSavedPosition = Duration.zero;

  /// BUG-02: most recent position observed, used as the value written when a
  /// save completes.
  Duration _lastEmittedPosition = Duration.zero;

  /// Incremented when [resetSavedPosition] runs so an in-flight save from the
  /// previous track cannot overwrite the reset [_lastSavedPosition].
  int _saveResetGeneration = 0;

  /// Standard throttled stream (~250ms) for UI progress bars, scrobbling, and telemetry.
  Stream<Duration> get positionStream => _positionSubject.stream;

  /// High-rate stream (~16ms, 60fps) for fluid waveform seeks.
  Stream<Duration> get highRatePositionStream =>
      _highRatePositionSubject.stream;

  PlaybackStateCoordinator({
    required this.onSavePositionRequested,
    this.saveInterval = const Duration(seconds: 5),
    this.minDeltaMs = 500,
  }) {
    _initSaveTimer();
  }

  void _initSaveTimer() {
    _saveTimer?.cancel();
    _saveTimer = Timer.periodic(saveInterval, (_) {
      if (_disposed) return;
      // Skip periodic write if position delta since last save is under the threshold (I4)
      final delta =
          (_lastEmittedPosition - _lastSavedPosition).inMilliseconds.abs();
      if (delta < minDeltaMs) return;
      _executeSave();
    });
  }

  /// Runs a pending position save. Kept synchronous at the call site: the dirty
  /// flag is cleared before invoking the callback (so callers observing state
  /// immediately see it clean) and restored if the callback fails, so a failed
  /// write is retried on the next tick (BUG-10).
  void _executeSave() {
    if (_disposed || !_positionDirty || _saveInFlight) return;
    _positionDirty = false;
    _saveInFlight = true;
    final positionAtSave = _lastEmittedPosition;
    final resetGenAtSave = _saveResetGeneration;
    try {
      onSavePositionRequested().then((_) {
        if (!_disposed && _saveResetGeneration == resetGenAtSave) {
          _lastSavedPosition = positionAtSave;
        }
      }).catchError((Object e, StackTrace st) {
        _positionDirty = true;
        if (!_disposed) {
          ErrorLogger.log(
            'Failed to persist playback position',
            error: e,
            stackTrace: st,
            category: 'PlaybackStateCoordinator',
          );
        }
      }).whenComplete(() {
        _saveInFlight = false;
      });
    } catch (e, st) {
      _saveInFlight = false;
      _positionDirty = true;
      if (!_disposed) {
        ErrorLogger.log(
          'Failed to persist playback position',
          error: e,
          stackTrace: st,
          category: 'PlaybackStateCoordinator',
        );
      }
    }
  }

  /// Called on player position stream tick.
  void onPositionTick(Duration pos, {bool markDirty = true}) {
    if (_disposed) return;
    _lastEmittedPosition = pos;
    final now = DateTime.now().millisecondsSinceEpoch;

    // High-rate emission (~16ms granularity for 60 FPS waveform tracking)
    if (now - _lastHighRatePositionEmitMs >= 16 || pos == Duration.zero) {
      _lastHighRatePositionEmitMs = now;
      if (!_highRatePositionSubject.isClosed) {
        _highRatePositionSubject.add(pos);
      }
    }

    // Standard emission (~250ms granularity)
    if (now - _lastStandardPositionEmitMs >= 250 || pos == Duration.zero) {
      _lastStandardPositionEmitMs = now;
      if (!_positionSubject.isClosed) {
        _positionSubject.add(pos);
      }
    }

    // BUG-02/21: only dirty when the position actually differs from the last
    // value written, so pausing (or an unchanged tick) stops the 2s disk write.
    if (markDirty && pos != _lastSavedPosition) {
      markPositionDirty();
    }
  }

  /// Emits [pos] immediately on both standard and high-rate streams (for seeks
  /// and session restores) without waiting for the 16ms/250ms throttle windows.
  void emitImmediatePosition(Duration pos) {
    if (_disposed) return;
    _lastEmittedPosition = pos;
    final now = DateTime.now().millisecondsSinceEpoch;
    _lastHighRatePositionEmitMs = now;
    _lastStandardPositionEmitMs = now;
    if (!_highRatePositionSubject.isClosed) {
      _highRatePositionSubject.add(pos);
    }
    if (!_positionSubject.isClosed) {
      _positionSubject.add(pos);
    }
  }

  /// Resets the emit throttles so the next [onPositionTick] broadcasts on both
  /// the standard and high-rate streams immediately. Call after a seek: a jump
  /// to a non-zero position otherwise waits out the 16ms/250ms windows and the
  /// UI shows a stale position until the next tick.
  void notifySeek() {
    if (_disposed) return;
    _lastHighRatePositionEmitMs = 0;
    _lastStandardPositionEmitMs = 0;
  }

  /// Marks position as needing persistence on next periodic timer tick.
  void markPositionDirty() {
    if (_disposed) return;
    _positionDirty = true;
  }

  /// Clears any pending dirty flag without forcing a save (e.g. after stop).
  void clearDirty() {
    _positionDirty = false;
  }

  /// Resets the tracked saved position when changing tracks so ticks at the
  /// same offset as the previous track still dirty persistence.
  void resetSavedPosition() {
    _saveResetGeneration++;
    _lastSavedPosition = Duration.zero;
  }

  /// Stops the periodic save timer cleanly before player teardown in stop().
  void pauseSaving() {
    _saveTimer?.cancel();
    _saveTimer = null;
  }

  /// Restarts the periodic save timer if playback resumes after stop().
  void resumeSaving() {
    if (_disposed || _saveTimer != null) return;
    _initSaveTimer();
  }

  bool get isPositionDirty => _positionDirty;

  void triggerSaveIfDirty() {
    if (_disposed) return;
    _executeSave();
  }

  void dispose() {
    // BUG-30: mark disposed before cancelling so an in-flight timer callback
    // bails out immediately.
    _disposed = true;
    _saveTimer?.cancel();
    _saveTimer = null;
    _positionDirty = false;
    _saveInFlight = false;
    _lastSavedPosition = Duration.zero;
    _lastEmittedPosition = Duration.zero;
    if (!_positionSubject.isClosed) {
      _positionSubject.close();
    }
    if (!_highRatePositionSubject.isClosed) {
      _highRatePositionSubject.close();
    }
  }
}
