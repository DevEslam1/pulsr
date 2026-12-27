part of 'audio_handler.dart';

/// Crossfade admission, cleanup, and dual-player handover extracted from
/// [PulsrAudioQueueEngine] to keep the queue engine within the size ratchet.
extension PulsrAudioQueueCrossfade on PulsrAudioQueueEngine {
  /// Readiness gate for crossfade: the incoming player must be decodable
  /// (ready/buffering) with enough buffered audio to cover the fade start.
  bool _canStartCrossfade(AudioPlayer incoming) {
    final ps = incoming.processingState;
    if (ps != ProcessingState.ready && ps != ProcessingState.buffering) {
      return false;
    }
    try {
      return incoming.bufferedPosition > const Duration(seconds: 2);
    } catch (_) {
      return true;
    }
  }

  Future<void> _cleanupSelfAbortedCrossfade(double restoreVolume) async {
    try {
      await _inactivePlayer.dspClearGainCurve();
    } catch (e, st) {
      ErrorLogger.log('Failed to clear gain curve on inactive player',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
    try {
      await _activePlayer.dspClearGainCurve();
    } catch (e, st) {
      ErrorLogger.log('Failed to clear gain curve on active player',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
    try {
      await _inactivePlayer.stop();
    } catch (e, st) {
      ErrorLogger.log('Failed to stop inactive player',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
    try {
      await _inactivePlayer.setSpeed(_userBaseSpeed);
    } catch (e, st) {
      ErrorLogger.log('Failed to reset inactive player speed on abort',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
    try {
      await _activePlayer.setVolume(restoreVolume);
    } catch (e, st) {
      ErrorLogger.log('Failed to restore active player volume',
          error: e, stackTrace: st, category: 'AudioHandler');
    }
  }

  Future<void> _startCrossfade(int nextIndex) async {
    if (nextIndex < 0 || nextIndex >= _songs.length) return;
    if (_crossfadeManager.isCrossfading ||
        _crossfadeStartInFlight ||
        !_activePlayer.playing) {
      return;
    }
    final admissionFadeId = _crossfadeManager.currentFadeId;
    _crossfadeStartInFlight = true;
    if (!await _tripleBufferPipeline.claimInactive(PlayerClaim.crossfade)) {
      _crossfadeStartInFlight = false;
      return;
    }
    bool claimReleased = false;
    try {
      return await _crossfadeManager.protect(() async {
        if (_crossfadeManager.isCrossfading) return;
        if (nextIndex < 0 || nextIndex >= _songs.length) return;
        // Nothing to fade from. The trigger is a position tick, so it can be
        // delivered AFTER a pause already ran cancel() - which found no fade
        // yet and returned - leaving this fade to start the incoming player
        // audible while the transport stays paused: audio the user cannot
        // stop from the UI, with the old track still shown.
        if (!_activePlayer.playing ||
            _crossfadeManager.currentFadeId != admissionFadeId) {
          return;
        }
        _crossfadeManager.beginCrossfade(nextIndex);
        final currentFadeId = _crossfadeManager.nextFadeId();
        // Feeds CrossfadeManager.triggerMargin: the next fade must fire early
        // enough to cover THIS transition's real prepare time.
        final prepStopwatch = Stopwatch()..start();

        final initialActiveVolume = _calculateReplayGainVolume(currentSong);
        _preCrossfadeVolume = initialActiveVolume;
        try {
          final nextSong = _songs[nextIndex];
          final songId = nextSong.id;
          final fastArtUri = nextSong.artworkUri != null
              ? Uri.tryParse(nextSong.artworkUri!)
              : (nextSong.remoteArtworkUrl != null
                  ? Uri.tryParse(nextSong.remoteArtworkUrl!)
                  : ArtworkUriResolver.getCachedArtworkUri(songId));
          if (!_songs.any((s) => s.id == songId)) {
            await _cleanupSelfAbortedCrossfade(initialActiveVolume);
            return;
          }
          ArtworkUriResolver.resolveArtworkUri(nextSong).then((artUri) {
            if (artUri != null &&
                artUri != fastArtUri &&
                _crossfadeManager.currentFadeId == currentFadeId &&
                _currentIndex == nextIndex) {
              mediaItem
                  .add(PulsrAudioHandler._songToMediaItem(nextSong, artUri));
            }
          }).catchError((_) {});
          if (!_songs.any((s) => s.id == songId)) {
            await _cleanupSelfAbortedCrossfade(initialActiveVolume);
            return;
          }
          // Resolving a YouTube URL can take seconds. If a skip/stop cancelled this
          // fade meanwhile, cancel() already owns and reset both players — bail
          // out without mutating the superseding track's volume or preload.
          if (_crossfadeManager.currentFadeId != currentFadeId) return;

          final baseSpeed = perSongPlaybackStore
                  .getSpeed(PulsrAudioHandler.trackKeyFor(nextSong)) ??
              _userBaseSpeed;
          final basePitch = perSongPlaybackStore
                  .getPitch(PulsrAudioHandler.trackKeyFor(nextSong)) ??
              _pitch;
          // Synchronize speed and pitch on inactive player before loading & playback
          await _inactivePlayer.setSpeed(baseSpeed);
          await _inactivePlayer.setPitch(basePitch);

          final canReusePreload =
              _tripleBufferPipeline.preloadedSongId == nextSong.id &&
                  _tripleBufferPipeline.preloadedSource != null;
          if (!canReusePreload) {
            final artUri = await ArtworkUriResolver.resolveArtworkUri(nextSong);
            final item = PulsrAudioHandler._songToMediaItem(nextSong, artUri);
            final source = await _resolveAudioSource(nextSong, item);
            if (_crossfadeManager.currentFadeId != currentFadeId) return;
            await _inactivePlayer.setAudioSource(source, preload: true);
          }
          _tripleBufferPipeline.clearPreload();
          if (_crossfadeManager.currentFadeId != currentFadeId) return;
          if (!_songs.any((s) => s.id == songId)) {
            await _cleanupSelfAbortedCrossfade(initialActiveVolume);
            return;
          }

          await _inactivePlayer.setVolume(0.0);
          try {
            await _inactivePlayer
                .play()
                .timeout(const Duration(milliseconds: 1000));
          } catch (playErr) {
            try {
              await _inactivePlayer
                  .play()
                  .timeout(const Duration(milliseconds: 3000));
            } on TimeoutException {
              ErrorLogger.log(
                  'Inactive player hung on play(); aborting crossfade',
                  category: 'AudioHandler');
              rethrow;
            } catch (e, st) {
              ErrorLogger.log(
                  'Inactive player retry play failed during crossfade',
                  error: e,
                  stackTrace: st,
                  category: 'AudioHandler');
            }
          }

          // FIX-B02: Abort if crossfade ID changed during play() await
          if (_crossfadeManager.currentFadeId != currentFadeId) return;

          // Poll until the decoder has produced its first audio frame
          // (processingState == ready/buffering with playing==true), or until
          // 1000ms have elapsed as a safety cap.
          const maxSettleMs = 1000;
          var settleWaited = 0;
          while (settleWaited < maxSettleMs) {
            final ps = _inactivePlayer.processingState;
            if (ps == ProcessingState.ready ||
                ps == ProcessingState.buffering) {
              break;
            }
            await Future.delayed(const Duration(milliseconds: 20));
            settleWaited += 20;
          }

          // FIX-B02: Abort if crossfade ID changed during settle loop
          if (_crossfadeManager.currentFadeId != currentFadeId) return;

          final ps = _inactivePlayer.processingState;
          if (ps != ProcessingState.ready && ps != ProcessingState.buffering) {
            ErrorLogger.log(
                'Inactive player not ready for crossfade (state: $ps); falling back to direct transition',
                category: 'AudioHandler');
            await _cleanupSelfAbortedCrossfade(initialActiveVolume);
            _preCrossfadeVolume = null;
            await playSongAt(nextIndex);
            return;
          }

          // Readiness gate: require enough buffered audio to cover the fade
          // start before opening the gain ramp; otherwise delay briefly or
          // fall back to a hard transition to avoid a truncated fade.
          if (!_canStartCrossfade(_inactivePlayer)) {
            await Future.delayed(const Duration(milliseconds: 250));
            if (_crossfadeManager.currentFadeId != currentFadeId) return;
            if (!_canStartCrossfade(_inactivePlayer)) {
              ErrorLogger.log(
                  'Inactive player under-buffered for crossfade; falling back to direct transition',
                  category: 'AudioHandler');
              await _cleanupSelfAbortedCrossfade(initialActiveVolume);
              _preCrossfadeVolume = null;
              await playSongAt(nextIndex);
              return;
            }
          }

          // One extra mixer period so the audio sink has settled at zero before
          // the gain ramp opens — eliminates the brief full-volume transient.
          await Future.delayed(const Duration(milliseconds: 20));

          if (_crossfadeManager.currentFadeId != currentFadeId) return;

          final active = _activePlayer;
          final inactive = _inactivePlayer;

          // Arbitrate the transition now that the incoming player is ready
          // (item 9). The arbiter clamps the effective fade (BPM alignment can
          // make it longer than the base duration) to `remaining - 0.5s` so the
          // ramp can never outlast the outgoing track and leave it to hit
          // ProcessingState.completed mid-fade (one-sided fade); it also falls
          // back to a hard switch when < 1s of the track remains. The incoming-
          // buffer guard is intentionally bypassed (null): streaming players
          // buffer incrementally and never reach the 50%-ahead the arbiter's
          // fraction guard expects — readiness is already enforced above by
          // _canStartCrossfade.
          final outDuration = _activePlayer.duration;
          final remaining = (outDuration != null && outDuration > Duration.zero)
              ? outDuration - _activePlayer.position
              : Duration.zero;
          final decision = CrossfadeManager.arbitrateTransition(
            configuredCrossfade: _crossfadeManager.effectiveTransitionDuration(
              trackId: nextSong.id.toString(),
            ),
            remainingTrackDuration: remaining,
            isSameDecoderConfig: true,
            isRepeatOne: _activePlayer.loopMode == LoopMode.one,
            nextTrackBufferedFraction: null,
          );
          if (decision.isGapless) {
            ErrorLogger.log(
                'Crossfade arbitration chose a hard transition: ${decision.reason}',
                category: 'AudioHandler');
            await _cleanupSelfAbortedCrossfade(initialActiveVolume);
            _preCrossfadeVolume = null;
            await playSongAt(nextIndex);
            return;
          }
          final targetNextVolume = _calculateReplayGainVolume(nextSong);
          final isRepeatOne = _activePlayer.loopMode == LoopMode.one;

          // Automix transition planning
          TransitionPlan? automixPlan;
          Duration fadeDuration = decision.effectiveDuration;

          if (_crossfadeManager.automixEnabled) {
            try {
              final outDurationSec =
                  (outDuration?.inMilliseconds ?? 0) / 1000.0;
              final inDurationSec = (nextSong.durationMs > 0
                      ? nextSong.durationMs
                      : (_inactivePlayer.duration?.inMilliseconds ?? 0)) /
                  1000.0;
              final currentSongTrackId = currentSong?.id.toString() ?? '';
              final nextSongTrackId = nextSong.id.toString();

              final outAnalysis =
                  _crossfadeManager.bpmDetector.estimateTrackAnalysis(
                trackId: currentSongTrackId,
                durationSeconds: outDurationSec,
                explicitBpm: _crossfadeManager.bpmOverrides[currentSongTrackId],
              );
              final inAnalysis =
                  _crossfadeManager.bpmDetector.estimateTrackAnalysis(
                trackId: nextSongTrackId,
                durationSeconds: inDurationSec,
                explicitBpm: _crossfadeManager.bpmOverrides[nextSongTrackId],
              );

              final posSec = _activePlayer.position.inMilliseconds / 1000.0;
              automixPlan = AutomixTransitionPlanner.planTransition(
                outgoing: outAnalysis,
                incoming: inAnalysis,
                outgoingCurrentTime: posSec,
                outgoingDuration: outDurationSec,
                incomingDuration: inDurationSec,
                fallbackDuration: fadeDuration,
                advancedAutomix: true,
              );

              if (!automixPlan.blocked && automixPlan.fadeSeconds > 0) {
                fadeDuration = automixPlan.fadeDuration;
                // Cue incoming track if mix-in cue is specified
                if (automixPlan.incomingCueTime > 0.05) {
                  await _inactivePlayer.seek(automixPlan.incomingCueDuration);
                }
                // Tempo stretch: adjust playback speed on incoming track if needed
                if ((automixPlan.incomingPlaybackRate - 1.0).abs() > 0.001) {
                  final targetSpeed =
                      (baseSpeed * automixPlan.incomingPlaybackRate)
                          .clamp(0.25, 3.0);
                  await _inactivePlayer.setSpeed(targetSpeed);
                }
              }
            } catch (e, st) {
              ErrorLogger.log(
                'Automix transition calculation error, falling back to standard crossfade',
                error: e,
                stackTrace: st,
                category: 'AudioHandler',
              );
            }
          }

          // Pre-buffer track N+2 into _prefetchPlayer during crossfade window
          // (gated on depth>=2 so minimal-bucket / critical-battery skips it).
          final nextNextIndex = _activePlayer.shuffleModeEnabled
              ? null
              : (nextIndex + 1 < _songs.length
                  ? nextIndex + 1
                  : (_activePlayer.loopMode == LoopMode.all && _songs.isNotEmpty
                      ? (nextIndex + 1) % _songs.length
                      : null));
          if (_preloadCountForCurrentBucket >= 2 &&
              nextNextIndex != null &&
              nextNextIndex != nextIndex &&
              nextNextIndex >= 0 &&
              nextNextIndex < _songs.length) {
            unawaited(
                _tripleBufferPipeline.prefetchAhead(_songs[nextNextIndex]));
          }

          // The incoming player is decodable and the sink has settled: all
          // of the fade's fixed overhead is now known.
          _crossfadeManager.recordPrepDuration(prepStopwatch.elapsed);
          await _crossfadeManager.crossfadeVolumes(
            active: active,
            inactive: inactive,
            fromActiveVol:
                (initialActiveVolume * _sleepFadeFactor).clamp(0.0, 1.0),
            toInactiveVol:
                (targetNextVolume * _sleepFadeFactor).clamp(0.0, 1.0),
            duration: fadeDuration,
            fadeId: currentFadeId,
            isRepeatOne: isRepeatOne,
            transitionPlan: automixPlan,
          );

          if (_crossfadeManager.currentFadeId != currentFadeId) return;

          final resolvedIndex = _songs.indexWhere((s) => s.id == songId);
          if (resolvedIndex == -1) {
            await _cleanupSelfAbortedCrossfade(initialActiveVolume);
            return;
          }

          _isPlayerAActive = !_isPlayerAActive;
          _generationCounter++;
          _queueStateMachine.commitTransitionTo(
            resolvedIndex,
            shuffleModeEnabled: _activePlayer.shuffleModeEnabled,
          );
          _savedQueueIndex = resolvedIndex;
          if ((_activePlayer.speed - baseSpeed).abs() > 0.001) {
            try {
              await _activePlayer.setSpeed(baseSpeed);
            } catch (e, st) {
              ErrorLogger.log('Failed to restore speed after crossfade swap',
                  error: e, stackTrace: st, category: 'AudioHandler');
            }
          }

          final currentSessionId =
              _isPlayerAActive ? _playerASessionId : _playerBSessionId;
          _audioSessionIdRouter.handleSessionId(
              currentSessionId ?? _activePlayer.androidAudioSessionId);
          await _pushNativeReplayGain(nextSong);
          try {
            await _applyPlayerOutputVolume(
              _activePlayer,
              _calculateReplayGainVolume(nextSong),
              song: nextSong,
            );
          } catch (e, st) {
            ErrorLogger.log('Failed to apply replay gain volume on swap',
                error: e, stackTrace: st, category: 'AudioHandler');
          }
          final initialArtUri =
              ArtworkUriResolver.getCachedArtworkUri(songId) ?? fastArtUri;
          mediaItem
              .add(PulsrAudioHandler._songToMediaItem(nextSong, initialArtUri));
          ArtworkUriResolver.resolveArtworkUri(nextSong).then((artUri) {
            if (artUri != null &&
                artUri != initialArtUri &&
                _crossfadeManager.currentFadeId == currentFadeId &&
                currentSong?.id == songId) {
              mediaItem
                  .add(PulsrAudioHandler._songToMediaItem(nextSong, artUri));
            }
          }).catchError((_) {});
          _notifyTrackChanged(nextSong);
          _planNextStreamResolution();
          _repository.recordPlayHistory(nextSong.id);
          _broadcastState(_activePlayer.playbackEvent);

          // Clear the native gain curve BEFORE stop() while the player is still
          // active on the platform channel, then allow the pipeline to drain before stop.
          // Re-read outgoing player reference in case of mid-delay skip or swap (M-05).
          final outgoing = _inactivePlayer;
          try {
            await outgoing.dspClearGainCurve();
          } catch (e, st) {
            ErrorLogger.log('Failed to clear gain curve on outgoing player',
                error: e, stackTrace: st, category: 'AudioHandler');
          }
          await Future.delayed(const Duration(milliseconds: 80));
          if (_disposed || _crossfadeManager.currentFadeId != currentFadeId) {
            return;
          }
          final outgoingAfterDelay = _inactivePlayer;
          try {
            await outgoingAfterDelay.stop();
          } catch (e, st) {
            ErrorLogger.log(
                'Failed to stop outgoing player after crossfade delay',
                error: e,
                stackTrace: st,
                category: 'AudioHandler');
          }
          try {
            await outgoingAfterDelay.setVolume(_volume);
          } catch (e, st) {
            ErrorLogger.log('Failed to reset outgoing volume in crossfade',
                error: e, stackTrace: st, category: 'AudioHandler');
          }
          // FIX-#5: During crossfade the outgoing player is manually stopped, so
          // ProcessingState.completed never fires.  Notify the sleep timer here
          // so track-count-based timers decrement correctly.
          notifySleepTrackCompleted();

          // Release the crossfade claim before scheduling lookahead preload so
          // preloadNext() can acquire PlayerClaim.prefetch on the newly-inactive player.
          _tripleBufferPipeline.releaseInactive(PlayerClaim.crossfade);
          claimReleased = true;
          _scheduleLookaheadPreload(resolvedIndex);
        } catch (e, st) {
          ErrorLogger.log('Error during crossfade playback',
              error: e, stackTrace: st, category: 'AudioHandler');
          if (_crossfadeManager.currentFadeId == currentFadeId) {
            try {
              await _inactivePlayer.stop();
            } catch (e, st) {
              ErrorLogger.log(
                  'Failed to stop inactive player during transition cleanup',
                  error: e,
                  stackTrace: st,
                  category: 'AudioHandler');
            }
            await _crossfadeManager.cancel(_inactivePlayer, _activePlayer,
                restoreVolume: _volume);
            _preCrossfadeVolume = null;
            if (nextIndex >= 0 && nextIndex < _songs.length) {
              try {
                await playSongAt(nextIndex);
              } catch (fallbackError, fallbackSt) {
                ErrorLogger.log('Crossfade fallback also failed',
                    error: fallbackError,
                    stackTrace: fallbackSt,
                    category: 'AudioHandler');
                if (!_errorSubject.isClosed) {
                  _errorSubject.add('Playback failed. Please try again.');
                }
                await _failCurrentPlayback(fatal: true);
              }
            }
          }
        } finally {
          if (_crossfadeManager.currentFadeId == currentFadeId) {
            _crossfadeManager.finishCrossfade();
            // The active player now carries the NEW track's replay-gain
            // volume; keeping the outgoing track's value made a later
            // pause/seek restore the wrong gain.
            _preCrossfadeVolume = null;
          }
          // If superseded (_crossfadeManager.currentFadeId != currentFadeId),
          // the superseding cancel()/caller owns the players; never overwrite
          // its active volume or stop its new preload here.
        }
      });
    } finally {
      _crossfadeStartInFlight = false;
      if (!claimReleased) {
        _tripleBufferPipeline.releaseInactive(PlayerClaim.crossfade);
      }
    }
  }
}
