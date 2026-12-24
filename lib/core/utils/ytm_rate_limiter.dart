// lib/core/utils/ytm_rate_limiter.dart
import 'dart:async';
import 'dart:math';
import 'package:clock/clock.dart';
import 'package:mutex/mutex.dart' as pkg;
import 'package:shared_preferences/shared_preferences.dart';
import 'error_logger.dart';

/// Thin adapter over `package:mutex` so the app has a single mutex
/// implementation instead of a hand-rolled future chain.
class AsyncMutex {
  final pkg.Mutex _mutex = pkg.Mutex();

  Future<T> run<T>(Future<T> Function() action) => _mutex.protect(action);
}

/// Dart-side adaptive token-bucket rate limiter for YouTube Music API requests.
///
/// Prevents rapid-fire HTTP requests from the Dart layer from triggering
/// YouTube's IP-level 429 rate limiting, and manages a separate bucket for the backend.
class YtmRateLimiter {
  YtmRateLimiter._();
  static final YtmRateLimiter shared = YtmRateLimiter._();

  AsyncMutex _nativeMutex = AsyncMutex();

  static const String _keyTokens = 'ytm_rate_limiter_tokens';
  static const String _keyLastRefill = 'ytm_rate_limiter_last_refill';
  static const String _keyBackoffUntil = 'ytm_rate_limiter_backoff_until';

  SharedPreferences? _prefs;
  Timer? _persistDebounceTimer;

  // Native YTM pacing bucket
  static const int _maxTokens = 8;
  static const double _refillRate = 4.0; // tokens per second

  double _tokens = _maxTokens.toDouble();
  DateTime _lastRefill = clock.now();
  final _random = Random();

  DateTime _backoffUntil = DateTime.fromMillisecondsSinceEpoch(0);
  int _adaptiveMultiplier = 1;
  DateTime _lastRateLimitedAt = DateTime.fromMillisecondsSinceEpoch(0);

  final Map<String, Future<dynamic>> _inFlightRequests = {};

  Duration get cooldownRemaining {
    final now = clock.now();
    if (_backoffUntil.isAfter(now)) {
      return _backoffUntil.difference(now);
    }
    return Duration.zero;
  }

  bool get isCoolingDown => cooldownRemaining > Duration.zero;

  Future<void> restore() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final savedTokens = _prefs?.getDouble(_keyTokens);
      final savedLastRefill = _prefs?.getInt(_keyLastRefill);
      final savedBackoff = _prefs?.getInt(_keyBackoffUntil);

      if (savedTokens != null && savedLastRefill != null) {
        _tokens = savedTokens.clamp(0.0, _maxTokens.toDouble());
        _lastRefill = DateTime.fromMillisecondsSinceEpoch(savedLastRefill);
        _refill();
      }
      if (savedBackoff != null) {
        final deadline = DateTime.fromMillisecondsSinceEpoch(savedBackoff);
        if (deadline.isAfter(clock.now())) {
          _backoffUntil = deadline;
        }
      }
    } catch (e, st) {
      ErrorLogger.logSwallowed('YtmRateLimiter._refill', e, st);
    }
  }

  void _persist({bool immediate = false}) {
    if (immediate) {
      _persistDebounceTimer?.cancel();
      _persistDebounceTimer = null;
      _writeToPrefs();
      return;
    }
    if (_persistDebounceTimer != null) return;
    _persistDebounceTimer = Timer(const Duration(seconds: 30), () {
      _persistDebounceTimer = null;
      _writeToPrefs();
    });
  }

  void _writeToPrefs() {
    if (_prefs != null) {
      _prefs!.setDouble(_keyTokens, _tokens).catchError((_) => false);
      _prefs!
          .setInt(_keyLastRefill, _lastRefill.millisecondsSinceEpoch)
          .catchError((_) => false);
      _prefs!
          .setInt(_keyBackoffUntil, _backoffUntil.millisecondsSinceEpoch)
          .catchError((_) => false);
    } else {
      SharedPreferences.getInstance().then((p) {
        _prefs = p;
        p.setDouble(_keyTokens, _tokens).catchError((_) => false);
        p
            .setInt(_keyLastRefill, _lastRefill.millisecondsSinceEpoch)
            .catchError((_) => false);
        p
            .setInt(_keyBackoffUntil, _backoffUntil.millisecondsSinceEpoch)
            .catchError((_) => false);
      }).catchError((e, st) {
        ErrorLogger.log('Failed to persist YtmRateLimiter tokens',
            error: e, stackTrace: st, category: 'YtmRateLimiter');
      });
    }
  }

  /// In-flight request deduplication: identical requests share a single future
  Future<T> runDeduplicated<T>(String key, Future<T> Function() task) async {
    if (_inFlightRequests.containsKey(key)) {
      return await (_inFlightRequests[key] as Future<T>);
    }

    final future = task();
    _inFlightRequests[key] = future;
    try {
      final result = await future;
      return result;
    } finally {
      if (identical(_inFlightRequests[key], future)) {
        _inFlightRequests.remove(key);
      }
    }
  }

  /// Test-only: restores pristine bucket/backoff state.
  static void debugReset() {
    // The mutexes must be replaced too: their queue tail is a future owned by
    // whatever zone last used it, so a permit acquired under a torn-down
    // `fakeAsync` zone would leave every later caller chained to a future that
    // can no longer be delivered.
    shared._nativeMutex = AsyncMutex();

    shared._persistDebounceTimer?.cancel();
    shared._persistDebounceTimer = null;
    shared._tokens = _maxTokens.toDouble();
    shared._lastRefill = clock.now();
    shared._backoffUntil = DateTime.fromMillisecondsSinceEpoch(0);
    shared._adaptiveMultiplier = 1;
    shared._lastRateLimitedAt = DateTime.fromMillisecondsSinceEpoch(0);

    shared._inFlightRequests.clear();
  }

  /// Clears backoffs, restores full token capacity, and cancels in-flight throttling
  /// when a network route changes (e.g. Wi-Fi -> mobile, VPN toggle).
  void resetAfterNetworkChange() {
    _tokens = _maxTokens.toDouble();
    _lastRefill = clock.now();
    _backoffUntil = DateTime.fromMillisecondsSinceEpoch(0);
    _adaptiveMultiplier = 1;
    _lastRateLimitedAt = DateTime.fromMillisecondsSinceEpoch(0);
    _inFlightRequests.clear();
    _persist(immediate: true);
  }

  /// Acquires a permit before making a native YTM request.
  /// If [fastFail] is true and an active backoff window is longer than 30s,
  /// throws a [TimeoutException] immediately instead of blocking the async mutex for minutes.
  Future<void> acquirePermit({bool fastFail = false, Duration? maxWait}) async {
    final deadline = maxWait != null ? clock.now().add(maxWait) : null;
    while (true) {
      // Hold _nativeMutex only to inspect/update limiter state; release before sleeping
      // so concurrent callers can fail fast or observe live state updates.
      final waitDuration = await _nativeMutex.run(() async {
        final now = clock.now();
        if (now.isBefore(_backoffUntil)) {
          final backoffRemaining = _backoffUntil.difference(now);
          if (fastFail && backoffRemaining > const Duration(seconds: 30)) {
            throw TimeoutException(
                'Rate limiter in long backoff (${backoffRemaining.inSeconds}s remaining)');
          }
          if (deadline != null && now.add(backoffRemaining).isAfter(deadline)) {
            throw TimeoutException(
                'Rate limiter backoff ${backoffRemaining.inSeconds}s exceeds ${maxWait!.inSeconds}s budget');
          }
          return backoffRemaining;
        }

        _refill();
        if (_tokens >= 1.0) {
          _tokens -= 1.0;
          _persist();
          return Duration.zero;
        }

        // Wait for the next token to become available
        final waitMs =
            ((1.0 - _tokens) / _refillRate * 1000).ceil().clamp(10, 5000);
        final tokenWait = Duration(milliseconds: waitMs);
        if (deadline != null && now.add(tokenWait).isAfter(deadline)) {
          throw TimeoutException(
              'Rate limiter token wait ${waitMs}ms exceeds ${maxWait!.inSeconds}s budget');
        }
        return tokenWait;
      });

      if (waitDuration == Duration.zero) {
        return;
      }
      await Future<void>.delayed(waitDuration);
    }
  }

  /// Called when a 429 rate-limit response is received from native YouTube.
  /// [_adaptiveMultiplier] actually scales the backoff (previously it was
  /// incremented but never read), so repeated blocks cool down longer.
  void onRateLimited([int? retryAfterSeconds]) {
    final now = clock.now();
    _lastRateLimitedAt = now;
    _adaptiveMultiplier = (_adaptiveMultiplier * 2).clamp(1, 16);

    if (retryAfterSeconds != null && retryAfterSeconds > 0) {
      // Capped: a `Retry-After` is a hint from a remote party, and this window
      // is persisted, so an outsized value (or a header from a proxy that is not
      // YouTube) used to freeze every native request for hours — across app
      // restarts — with no way to clear it.
      final seconds = retryAfterSeconds.clamp(1, _maxRetryAfterSeconds);
      final jitter = Duration(milliseconds: _random.nextInt(1000));
      _backoffUntil = now.add(Duration(seconds: seconds) + jitter);
    } else {
      final remaining = _backoffUntil.isAfter(now)
          ? _backoffUntil.difference(now)
          : Duration.zero;
      // Fresh block scales with the adaptive multiplier (repeated 429s cool
      // down longer); an in-progress window extends by doubling, capped.
      var base = remaining == Duration.zero
          ? Duration(seconds: 2 * _adaptiveMultiplier)
          : remaining * 2;
      final jitter = Duration(milliseconds: _random.nextInt(1000));
      if (base.inSeconds > 30) base = const Duration(seconds: 30);
      _backoffUntil = now.add(base + jitter);
    }
    _persist(immediate: true);
  }

  /// Upper bound on any `Retry-After` we honour, for the same reason a browser
  /// bounds it: the value arrives from the network.
  static const int _maxRetryAfterSeconds = 300;

  /// Called on a successful native request.
  /// Never clears an active cooling window: one success through an alternate
  /// route must not instantly hammer the blocked route again. The window
  /// expires naturally; success only decays the adaptive multiplier after
  /// 10 minutes without a 429.
  void onSuccess() {
    final now = clock.now();
    if (_adaptiveMultiplier > 1 &&
        now.difference(_lastRateLimitedAt).inMinutes >= 10) {
      _adaptiveMultiplier = 1;
    }
    _persist();
  }

  void _refill() {
    final now = clock.now();
    final elapsed = now.difference(_lastRefill).inMilliseconds / 1000.0;
    _tokens =
        (_tokens + elapsed * _refillRate).clamp(0.0, _maxTokens.toDouble());
    _lastRefill = now;
  }
}
