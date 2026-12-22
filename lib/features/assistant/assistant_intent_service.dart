// lib/features/assistant/assistant_intent_service.dart
//
// Bridge between the Android assistant / search surface and the player.
// The native side (MainActivity) forwards MEDIA_PLAY_FROM_SEARCH extras and
// launcher shortcuts over 'com.pulsr.music/assistant'; this service parses
// them, resolves a plan through [AssistantResolver] and hands the plan to an
// injected player port, so the module never imports PlayerCubit.

import 'package:flutter/foundation.dart' show VoidCallback, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mutex/mutex.dart';

import '../../core/router/app_router.dart' show rootNavigatorKey;
import '../../core/utils/error_logger.dart';
import '../../core/widgets/pulsr_toast.dart';
import 'assistant_query.dart';
import 'assistant_resolver.dart';

/// Receives assistant requests and plays the resolved plan.
///
/// Inbound methods:
///  * `onSearchQuery` - a `Map` of search-intent extras (QUERY, PLAYLIST, ...).
///  * `onShortcut`    - a launcher shortcut id (`shortcut_play`, ...).
///
/// Identical requests inside [AssistantIntentService.dedupeWindow] are
/// dropped, because Android delivers the same intent twice on cold start
/// (pending intent plus channel call) and users double-tap shortcut bubbles.
///
/// The window is measured on a monotonic [Stopwatch], never on the wall clock:
/// a device time change must neither suppress a fresh request (backwards jump)
/// nor let a duplicate through (forward jump).
class AssistantIntentService {
  /// Creates the service and starts listening on the platform channel.
  ///
  /// [playPlan] is the player port the main agent wires to PlayerCubit.
  /// [monotonicClock] is an injectable elapsed-time source (time since an
  /// arbitrary fixed origin, never wall-clock) so the dedupe window is
  /// testable without waiting and immune to system clock changes.
  AssistantIntentService({
    required AssistantResolver resolver,
    required Future<void> Function(AssistantPlayPlan plan) playPlan,
    this.dedupeWindow = const Duration(seconds: 1),
    Duration Function()? monotonicClock,
    MethodChannel? channel,
    void Function(String message)? onFeedback,
    VoidCallback? onOpenSearch,
  })  : _resolver = resolver,
        _playPlan = playPlan,
        _monotonicClock = monotonicClock ?? _startMonotonicClock(),
        _channel = channel ?? const MethodChannel(channelName),
        _onFeedback = onFeedback,
        _onOpenSearch = onOpenSearch {
    _channel.setMethodCallHandler((call) async {
      await handleMethodCall(call);
      return null;
    });
  }

  /// Platforms channel shared with the native assistant bridge.
  static const String channelName = 'com.pulsr.music/assistant';

  /// How long an identical request is ignored after being handled.
  final Duration dedupeWindow;

  final AssistantResolver _resolver;
  final Future<void> Function(AssistantPlayPlan plan) _playPlan;
  final Duration Function() _monotonicClock;
  final MethodChannel _channel;
  final void Function(String message)? _onFeedback;
  final VoidCallback? _onOpenSearch;

  String? _lastSignature;
  Duration? _lastRequestElapsed;
  bool _disposed = false;
  final Mutex _dispatchMutex = Mutex();

  void _showFeedback(String message) {
    final handler = _onFeedback;
    if (handler != null) {
      handler(message);
      return;
    }
    final ctx = rootNavigatorKey.currentContext;
    if (ctx != null && ctx.mounted) {
      PulsrToast.show(ctx, message: message, isError: true);
    }
  }

  void _openSearch() {
    final handler = _onOpenSearch;
    if (handler != null) {
      handler();
      return;
    }
    final ctx = rootNavigatorKey.currentContext;
    if (ctx != null && ctx.mounted) {
      ctx.go('/search');
    }
  }

  /// Default time source for [dedupeWindow]: one [Stopwatch] per service.
  ///
  /// A stopwatch only advances with real elapsed time, so an NTP correction or
  /// manual clock change cannot make the delta negative (which used to latch
  /// dedupe on until the clock caught up) or larger than the window (which
  /// used to defeat dedupe for a genuine double delivery).
  static Duration Function() _startMonotonicClock() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsed;
  }

  /// Handles search-intent extras. Invalid requests are logged and dropped;
  /// this method never throws.
  Future<void> handle(Map<String, String?> extras) async {
    if (_disposed) return;
    final AssistantPlayRequest request;
    try {
      request = parseSearchExtras(extras);
    } on AssistantQueryError catch (e) {
      ErrorLogger.log(
        'Assistant request ignored: ${e.reason}',
        category: 'Assistant',
      );
      _showFeedback(e.reason);
      return;
    }
    await _dispatch(
      'search:${request.field.name}:${request.term}',
      () => _resolver.resolveSearchExtras(request),
    );
  }

  /// Handles a launcher shortcut id. Unknown ids are logged and ignored;
  /// `shortcut_search` navigates to `/search`.
  Future<void> handleShortcut(String shortcutId) async {
    if (_disposed) return;
    switch (shortcutId) {
      case 'shortcut_play':
        await _dispatch('shortcut:play', _resolver.resolveLastAlbum);
      case 'shortcut_shuffle':
        await _dispatch(
          'shortcut:shuffle',
          () => _resolver.resolveFavorites(shuffle: true),
        );
      case 'shortcut_favorites':
        await _dispatch('shortcut:favorites', _resolver.resolveFavorites);
      case 'shortcut_search':
        _openSearch();
      default:
        ErrorLogger.log(
          'Unknown assistant shortcut: $shortcutId',
          category: 'Assistant',
        );
    }
  }

  /// Stops listening on the channel and ignores further requests.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _channel.setMethodCallHandler(null);
  }

  /// Handles one inbound platform call (`onSearchQuery`, `onShortcut`).
  ///
  /// Public so tests can drive the channel contract without a binary
  /// messenger; production code only reaches it through the channel handler.
  @visibleForTesting
  Future<void> handleMethodCall(MethodCall call) async {
    if (_disposed) return;
    try {
      switch (call.method) {
        case 'onSearchQuery':
          await handle(_readExtras(call.arguments));
        case 'onShortcut':
          final arguments = call.arguments;
          if (arguments is String) {
            await handleShortcut(arguments);
          } else {
            ErrorLogger.log(
              'Assistant shortcut call carried no id',
              category: 'Assistant',
            );
          }
        case 'isReady':
          // Native readiness probe before it routes warm search intents here.
          // The handler existing is the whole answer.
          break;
        default:
          ErrorLogger.log(
            'Unhandled assistant channel method: ${call.method}',
            category: 'Assistant',
          );
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Assistant channel call failed: ${call.method}',
        error: e,
        stackTrace: st,
        category: 'Assistant',
      );
    }
  }

  /// Applies dedupe, then resolves and plays. Never rethrows.
  Future<void> _dispatch(
    String signature,
    Future<AssistantResolution> Function() resolve,
  ) =>
      _dispatchMutex.protect(() => _dispatchLocked(signature, resolve));

  Future<void> _dispatchLocked(
    String signature,
    Future<AssistantResolution> Function() resolve,
  ) async {
    if (_disposed) return;
    final now = _monotonicClock();
    final previousAt = _lastRequestElapsed;
    final elapsedSincePrevious = previousAt == null ? null : now - previousAt;
    if (_lastSignature == signature &&
        elapsedSincePrevious != null &&
        !elapsedSincePrevious.isNegative &&
        elapsedSincePrevious < dedupeWindow) {
      return;
    }
    _lastSignature = signature;
    _lastRequestElapsed = now;

    final AssistantResolution resolution;
    try {
      resolution = await resolve();
    } catch (e, st) {
      ErrorLogger.log(
        'Assistant resolver threw for $signature',
        error: e,
        stackTrace: st,
        category: 'Assistant',
      );
      _showFeedback('Unable to process voice request.');
      return;
    }

    switch (resolution) {
      case final AssistantResolutionFailure failure:
        ErrorLogger.log(
          'Assistant could not resolve $signature: ${failure.message}',
          category: 'Assistant',
        );
        _showFeedback(failure.message);
      case final AssistantPlayPlan plan:
        try {
          await _playPlan(plan);
        } catch (e, st) {
          ErrorLogger.log(
            'Assistant could not start playback for $signature',
            error: e,
            stackTrace: st,
            category: 'Assistant',
          );
          _showFeedback('Unable to start playback.');
        }
    }
  }

  /// Reads the channel payload as a string map without trusting its shape.
  Map<String, String?> _readExtras(Object? arguments) {
    if (arguments is! Map) return const <String, String?>{};
    final extras = <String, String?>{};
    for (final entry in arguments.entries) {
      final key = entry.key;
      if (key is! String) continue;
      final value = entry.value;
      extras[key] = value?.toString();
    }
    return extras;
  }
}
