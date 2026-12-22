package com.pulsr.music

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.support.v4.media.MediaBrowserCompat
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat
import android.util.SizeF
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.FileProvider
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import android.util.Log

class NowPlayingWidget : AppWidgetProvider() {

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        rotateWidgetToken(context)
        scheduleDebouncedWidgetUpdate(context, 0L)
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action != null && action.startsWith(WIDGET_ACTION_PREFIX)) {
            // Enforce authentic widget broadcast origin: require the process token
            // injected into PendingIntents created by our own AppWidget.
            // C-10: only the known transport actions are accepted — an arbitrary broadcast that merely
            // shares our prefix must not reach the action handler.
            if (!isTrustedWidgetAction(context, intent)) {
                android.util.Log.w("NowPlayingWidget", "Rejected unauthorized widget action: $action")
                // Self-heal stale tokens (e.g. after 24h idle rotation) by minting
                // and pushing fresh PendingIntents immediately without executing the action.
                scheduleDebouncedWidgetUpdate(context, 0L)
                return
            }
            handleWidgetAction(context, intent)
            return
        }

        // C-10: no repaint is driven by caller-supplied extras any more. Every
        // other broadcast (the launcher's APPWIDGET_UPDATE, options changes,
        // enable/disable, boot) is framework lifecycle and is handled below.
        if (action == AppWidgetManager.ACTION_APPWIDGET_UPDATE &&
            intent.getBooleanExtra(HomeWidgetPlugin.TRIGGERED_FROM_HOME_WIDGET, false)) {
            // Dart-driven update (home_widget). C-4: decide full vs progress-only
            // from the persisted content version instead of an Intent extra,
            // which home_widget's updateWidget() cannot carry.
            try {
                val appWidgetManager = AppWidgetManager.getInstance(context)
                val componentName = ComponentName(context, NowPlayingWidget::class.java)
                val appWidgetIds = intent.getIntArrayExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS)
                    ?: appWidgetManager.getAppWidgetIds(componentName)
                val data = HomeWidgetPlugin.getData(context)
                if (appWidgetIds != null && appWidgetIds.isNotEmpty()) {
                    for (appWidgetId in appWidgetIds) {
                        val progressOnly = shouldRenderProgressOnly(data, appWidgetId)
                        updateAppWidget(context, appWidgetManager, appWidgetId, progressOnly)
                    }
                }
            } catch (e: Throwable) {
                // Self-heal gracefully
                Log.w("NowPlayingWidget", "widget broadcast update failed", e)
            }
            return
        }

        // Launcher/OS lifecycle: must always render in full.
        super.onReceive(context, intent)
    }

    /// C-10: validate an inbound widget broadcast before acting on it.
    ///
    /// Accepts only the known transport actions (WIDGET_ACTIONS).
    /// On Android AppWidgets, PendingIntents are fired by the launcher process
    /// or system server when tapped, so `sentFromUid` is the launcher's UID (not this app's UID).
    /// Actions strictly within WIDGET_ACTIONS are safe media playback commands.
    private fun isTrustedWidgetAction(context: Context, intent: Intent): Boolean {
        val action = intent.action ?: return false
        if (action !in WIDGET_ACTIONS) return false

        // PendingIntents created by our widget inject EXTRA_WIDGET_TOKEN. External
        // broadcasts lacking a valid token must never execute playback actions;
        // checkCallingOrSelfPermission() inside BroadcastReceiver.onReceive() checks
        // Pulsr's own manifest grants and would erroneously pass for any sender.
        val token = intent.getStringExtra(EXTRA_WIDGET_TOKEN)
        return isValidWidgetToken(context, token)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        try {
            updateAppWidget(context, appWidgetManager, appWidgetId, false)
        } catch (e: Throwable) {
            Log.w("NowPlayingWidget", "onAppWidgetOptionsChanged update failed", e)
        }
    }

    private fun handleWidgetAction(context: Context, intent: Intent) {
        val prefs = HomeWidgetPlugin.getData(context)
        val currentDuration = getSafeLong(prefs, "durationMs", 0L)
        val currentPosition = getSafeLong(prefs, "positionMs", 0L)

        when (intent.action) {
            ACTION_PLAY_PAUSE -> {
                // C-3: the toggle decision reads the live MediaSession state, not
                // the widget's own prefs snapshot. A stale snapshot (media button,
                // Android Auto, another app) used to make the button perform the
                // inverse action. prefs remain display-only.
                performMediaAction(context, fallbackKeyCode = KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE) { controls, isPlaying, _, _ ->
                    if (isPlaying) controls.pause() else controls.play()
                }
            }
            ACTION_NEXT -> {
                performMediaAction(context, fallbackKeyCode = KeyEvent.KEYCODE_MEDIA_NEXT) { controls, _, _, _ ->
                    controls.skipToNext()
                }
            }
            ACTION_PREV -> {
                performMediaAction(context, fallbackKeyCode = KeyEvent.KEYCODE_MEDIA_PREVIOUS) { controls, _, _, _ ->
                    controls.skipToPrevious()
                }
            }
            ACTION_REWIND -> {
                // Live controller position prevents stale seek (B3)
                performMediaAction(
                    context,
                    fallbackKeyCode = KeyEvent.KEYCODE_MEDIA_REWIND
                ) { controls, _, livePos, _ ->
                    val newPos = (livePos - 10000L).coerceAtLeast(0L)
                    controls.seekTo(newPos)
                    prefs.edit().putLong("positionMs", newPos).apply()
                }
            }
            ACTION_FORWARD -> {
                // Live controller position & duration prevents stale seek (B3)
                performMediaAction(
                    context,
                    fallbackKeyCode = KeyEvent.KEYCODE_MEDIA_FAST_FORWARD
                ) { controls, _, livePos, liveDur ->
                    val maxDur = if (liveDur > 0) liveDur else livePos + 10000L
                    val newPos = (livePos + 10000L).coerceAtMost(maxDur)
                    controls.seekTo(newPos)
                    prefs.edit().putLong("positionMs", newPos).apply()
                }
            }
            ACTION_SEEK_RATIO -> {
                val ratio = intent.getFloatExtra(EXTRA_RATIO, 0.5f).coerceIn(0f, 1f)
                performMediaAction(context) { controls, _, _, liveDur ->
                    if (liveDur > 0) {
                        val seekPos = (liveDur * ratio).toLong().coerceIn(0L, liveDur)
                        controls.seekTo(seekPos)
                        prefs.edit().putLong("positionMs", seekPos).apply()
                    }
                }
            }
            ACTION_FAVORITE -> {
                val prevFavorite = getSafeBoolean(prefs, "isFavorite", false)
                val nextFavorite = !prevFavorite
                performMediaAction(
                    context,
                    onDispatched = { prefs.edit().putBoolean("isFavorite", nextFavorite).apply() },
                    onFailed = {
                        prefs.edit().putBoolean("isFavorite", prevFavorite).apply()
                        scheduleDebouncedWidgetUpdate(context, 0L)
                    },
                ) { controls, _, _, _ ->
                    controls.sendCustomAction("toggleFavorite", null)
                }
            }
            ACTION_SHUFFLE -> {
                val prevShuffle = getSafeBoolean(prefs, "isShuffle", false)
                val nextShuffle = !prevShuffle
                performMediaAction(
                    context,
                    onDispatched = { prefs.edit().putBoolean("isShuffle", nextShuffle).apply() },
                    onFailed = {
                        prefs.edit().putBoolean("isShuffle", prevShuffle).apply()
                        scheduleDebouncedWidgetUpdate(context, 0L)
                    },
                ) { controls, _, _, _ ->
                    controls.sendCustomAction("toggleShuffle", null)
                }
            }
            ACTION_REPEAT -> {
                val currentRepeat = getSafeString(prefs, "repeatMode", "off") ?: "off"
                val nextRepeat = when (currentRepeat) {
                    "off" -> "all"
                    "all" -> "one"
                    else -> "off"
                }
                performMediaAction(
                    context,
                    onDispatched = { prefs.edit().putString("repeatMode", nextRepeat).apply() },
                    onFailed = {
                        prefs.edit().putString("repeatMode", currentRepeat).apply()
                        scheduleDebouncedWidgetUpdate(context, 0L)
                    },
                ) { controls, _, _, _ ->
                    controls.sendCustomAction("toggleRepeat", null)
                }
            }
        }

        scheduleDebouncedWidgetUpdate(context, 300L)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            try {
                updateAppWidget(context, appWidgetManager, appWidgetId, false)
            } catch (e: Throwable) {
                Log.w("NowPlayingWidget", "onUpdate failed for widget $appWidgetId", e)
            }
        }
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        clearWidgetToken(context)
        synchronized(mediaBrowserLock) {
            try {
                cachedMediaBrowser?.disconnect()
            } catch (e: Throwable) {
                Log.d("NowPlayingWidget", "cachedMediaBrowser disconnect failed", e)
            }
            cachedMediaBrowser = null
            cachedMediaController = null
        }
        cachedArtworkBitmap = null
        cachedArtworkPath = null
        cachedArtworkMtime = 0L
        // A dismissed widget must re-render in full when it comes back.
        renderedContentVersions.clear()
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (id in appWidgetIds) {
            renderedContentVersions.remove(id)
        }
    }

    companion object {
        const val ACTION_PLAY_PAUSE = "com.pulsr.music.widget.PLAY_PAUSE"
        const val ACTION_NEXT = "com.pulsr.music.widget.NEXT"
        const val ACTION_PREV = "com.pulsr.music.widget.PREV"
        const val ACTION_REWIND = "com.pulsr.music.widget.REWIND"
        const val ACTION_FORWARD = "com.pulsr.music.widget.FORWARD"
        const val ACTION_SEEK_RATIO = "com.pulsr.music.widget.SEEK_RATIO"
        const val ACTION_FAVORITE = "com.pulsr.music.widget.FAVORITE"
        const val ACTION_SHUFFLE = "com.pulsr.music.widget.SHUFFLE"
        const val ACTION_REPEAT = "com.pulsr.music.widget.REPEAT"
        const val EXTRA_RATIO = "extra_ratio"
        internal const val EXTRA_WIDGET_TOKEN = "com.pulsr.music.widget.extra.TOKEN"
        private const val WIDGET_ACTION_PREFIX = "com.pulsr.music.widget."

        private const val TOKEN_GRACE_WINDOW_MS = 5 * 60 * 1000L
        private const val TOKEN_MAX_AGE_MS = 24 * 60 * 60 * 1000L // 24 hours

        private val secureRandom by lazy { java.security.SecureRandom() }
        private val widgetTokenLock = Any()

        @Volatile private var cachedActiveToken: String? = null
        @Volatile private var cachedTokenCreatedAt: Long = 0L
        @Volatile private var cachedPreviousToken: String? = null
        @Volatile private var cachedPreviousTokenExpiresAt: Long = 0L

        private fun generateToken(): String {
            val bytes = ByteArray(32)
            secureRandom.nextBytes(bytes)
            return android.util.Base64.encodeToString(bytes, android.util.Base64.NO_WRAP)
        }

        private fun hydrateTokenCacheIfNeeded(context: Context) {
            if (cachedActiveToken != null) return
            val prefs = context.getSharedPreferences("widget_tokens", Context.MODE_PRIVATE)
            cachedActiveToken = prefs.getString("token_active", null)
            cachedTokenCreatedAt = prefs.getLong("token_created_at", 0L)
            cachedPreviousToken = prefs.getString("token_previous", null)
            cachedPreviousTokenExpiresAt = prefs.getLong("token_prev_expires_at", 0L)
        }

        internal fun getWidgetToken(context: Context): String = synchronized(widgetTokenLock) {
            hydrateTokenCacheIfNeeded(context)
            val token = cachedActiveToken
            val createdAt = cachedTokenCreatedAt
            val now = System.currentTimeMillis()
            if (token != null && createdAt > 0L && (now - createdAt) < TOKEN_MAX_AGE_MS) {
                token
            } else {
                rotateWidgetToken(context)
            }
        }

        internal fun isValidWidgetToken(context: Context, candidate: String?): Boolean = synchronized(widgetTokenLock) {
            if (candidate.isNullOrEmpty()) return@synchronized false
            val active = getWidgetToken(context)
            if (candidate == active) return@synchronized true
            val previous = cachedPreviousToken
            val prevExpiresAt = cachedPreviousTokenExpiresAt
            previous != null && candidate == previous && System.currentTimeMillis() <= prevExpiresAt
        }

        fun rotateWidgetToken(context: Context): String = synchronized(widgetTokenLock) {
            hydrateTokenCacheIfNeeded(context)
            val prefs = context.getSharedPreferences("widget_tokens", Context.MODE_PRIVATE)
            val prevToken = cachedActiveToken
            val newToken = generateToken()
            val now = System.currentTimeMillis()
            cachedActiveToken = newToken
            cachedTokenCreatedAt = now
            val editor = prefs.edit()
                .putString("token_active", newToken)
                .putLong("token_created_at", now)
            if (prevToken != null) {
                val prevExpiresAt = now + TOKEN_GRACE_WINDOW_MS
                cachedPreviousToken = prevToken
                cachedPreviousTokenExpiresAt = prevExpiresAt
                editor.putString("token_previous", prevToken)
                editor.putLong("token_prev_expires_at", prevExpiresAt)
            } else {
                cachedPreviousToken = null
                cachedPreviousTokenExpiresAt = 0L
                editor.remove("token_previous")
                editor.remove("token_prev_expires_at")
            }
            editor.apply()
            newToken
        }

        fun clearWidgetToken(context: Context) = synchronized(widgetTokenLock) {
            cachedActiveToken = null
            cachedTokenCreatedAt = 0L
            cachedPreviousToken = null
            cachedPreviousTokenExpiresAt = 0L
            val prefs = context.getSharedPreferences("widget_tokens", Context.MODE_PRIVATE)
            prefs.edit().clear().apply()
        }

        internal fun resetTokenCacheForTesting() = synchronized(widgetTokenLock) {
            cachedActiveToken = null
            cachedTokenCreatedAt = 0L
            cachedPreviousToken = null
            cachedPreviousTokenExpiresAt = 0L
        }

        /// C-10: the complete set of broadcasts this receiver will act on.
        private val WIDGET_ACTIONS = setOf(
            ACTION_PLAY_PAUSE,
            ACTION_NEXT,
            ACTION_PREV,
            ACTION_REWIND,
            ACTION_FORWARD,
            ACTION_SEEK_RATIO,
            ACTION_FAVORITE,
            ACTION_SHUFFLE,
            ACTION_REPEAT,
        )

        private const val UNIFIED_ART_TARGET_PX = 192

        private var cachedMediaBrowser: MediaBrowserCompat? = null
        private var cachedMediaController: MediaControllerCompat? = null
        @Volatile private var cachedArtworkPath: String? = null
        @Volatile private var cachedArtworkMtime: Long = 0L
        @Volatile private var cachedArtworkBitmap: Bitmap? = null
        private val artworkExecutor = java.util.concurrent.Executors.newSingleThreadExecutor { r ->
            Thread(r, "PulsrWidgetArtwork").apply { isDaemon = true }
        }

        /// Content version rendered by the last *full* repaint per widget ID. Compared against
        /// the `contentVersion` the Dart side persists to recognise a progress-only
        /// tick (C-4).
        private val renderedContentVersions = ConcurrentHashMap<Int, Long>()

        private fun sendExplicitMediaButton(context: Context, keyCode: Int) {
            try {
                val eventDown = KeyEvent(KeyEvent.ACTION_DOWN, keyCode)
                val eventUp = KeyEvent(KeyEvent.ACTION_UP, keyCode)

                val mediaButtonIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                    setComponent(ComponentName(context, "androidx.media.session.MediaButtonReceiver"))
                    putExtra(Intent.EXTRA_KEY_EVENT, eventDown)
                }
                context.sendBroadcast(mediaButtonIntent)

                val mediaButtonIntentUp = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                    setComponent(ComponentName(context, "androidx.media.session.MediaButtonReceiver"))
                    putExtra(Intent.EXTRA_KEY_EVENT, eventUp)
                }
                context.sendBroadcast(mediaButtonIntentUp)
            } catch (e: Throwable) {
                Log.w("NowPlayingWidget", "sendExplicitMediaButton failed", e)
            }
        }

        private val mediaBrowserLock = Any()

        private val updateHandler = Handler(Looper.getMainLooper())
        @Volatile internal var pendingUpdateRunnable: Runnable? = null

        fun scheduleDebouncedWidgetUpdate(context: Context, delayMs: Long = 150L, isProgressOnly: Boolean = false) {
            val appContext = context.applicationContext ?: context
            pendingUpdateRunnable?.let { updateHandler.removeCallbacks(it) }
            val runnable = Runnable {
                pendingUpdateRunnable = null
                try {
                    val appWidgetManager = AppWidgetManager.getInstance(appContext)
                    val componentName = ComponentName(appContext, NowPlayingWidget::class.java)
                    val appWidgetIds = appWidgetManager.getAppWidgetIds(componentName)
                    if (appWidgetIds != null && appWidgetIds.isNotEmpty()) {
                        for (id in appWidgetIds) {
                            updateAppWidget(appContext, appWidgetManager, id, isProgressOnly)
                        }
                    }
                } catch (e: Throwable) {
                    Log.w("NowPlayingWidget", "debounced widget update failed", e)
                }
            }
            pendingUpdateRunnable = runnable
            updateHandler.postDelayed(runnable, delayMs)
        }

        /// C-4: true when the only thing that changed since the last full repaint
        /// is progress/position — i.e. the persisted content version still matches
        /// what was last rendered — and the artwork bitmap is still usable.
        private fun shouldRenderProgressOnly(data: SharedPreferences, appWidgetId: Int): Boolean {
            val cached = cachedArtworkBitmap
            if (cached == null || cached.isRecycled) return false
            val version = getSafeLong(data, "contentVersion", -1L)
            val lastRendered = renderedContentVersions[appWidgetId] ?: -1L
            return version >= 0L && version == lastRendered
        }

        /// C-3: whether the live session is in a state where "play/pause" should
        /// mean pause. Derived from the MediaController, never from widget prefs.
        private fun liveIsPlaying(controller: MediaControllerCompat): Boolean {
            return when (controller.playbackState?.state) {
                PlaybackStateCompat.STATE_PLAYING,
                PlaybackStateCompat.STATE_BUFFERING,
                PlaybackStateCompat.STATE_FAST_FORWARDING,
                PlaybackStateCompat.STATE_REWINDING -> true
                else -> false
            }
        }

        private fun performMediaAction(
            context: Context,
            fallbackKeyCode: Int? = null,
            timeoutMs: Long = 5000L,
            onDispatched: (() -> Unit)? = null,
            onFailed: (() -> Unit)? = null,
            action: (MediaControllerCompat.TransportControls, Boolean, Long, Long) -> Unit
        ) {
            try {
                val data = HomeWidgetPlugin.getData(context)
                val duration = getSafeLong(data, "durationMs", 0L)
                val position = getSafeLong(data, "positionMs", 0L)

                synchronized(mediaBrowserLock) {
                    val controller = cachedMediaController
                    if (controller != null && cachedMediaBrowser?.isConnected == true) {
                        // Live state, so play/pause can never invert (C-3), and seeks use real playback position (B3)
                        val livePos = controller.playbackState?.position ?: position
                        val liveDur = controller.metadata?.getLong(MediaMetadataCompat.METADATA_KEY_DURATION)?.takeIf { it > 0 } ?: duration
                        action(controller.transportControls, liveIsPlaying(controller), livePos, liveDur)
                        onDispatched?.invoke()
                        return
                    }
                }

                val appContext = context.applicationContext ?: context
                val mainHandler = Handler(Looper.getMainLooper())
                val actionExecuted = java.util.concurrent.atomic.AtomicBoolean(false)
                var timeoutRunnable: Runnable? = null
                var localBrowser: MediaBrowserCompat? = null

                val connectionCallback = object : MediaBrowserCompat.ConnectionCallback() {
                    override fun onConnected() {
                        timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
                        if (!actionExecuted.compareAndSet(false, true)) {
                            synchronized(mediaBrowserLock) {
                                try { localBrowser?.disconnect() } catch (e: Throwable) { Log.d("NowPlayingWidget", "localBrowser disconnect failed (already executed)", e) }
                            }
                            return
                        }
                        try {
                            val latestData = HomeWidgetPlugin.getData(appContext)
                            synchronized(mediaBrowserLock) {
                                val token = localBrowser?.sessionToken
                                if (token != null) {
                                    val newController = MediaControllerCompat(appContext, token)
                                    cachedMediaController = newController
                                    cachedMediaBrowser = localBrowser
                                    val livePos = newController.playbackState?.position ?: getSafeLong(latestData, "positionMs", 0L)
                                    val liveDur = newController.metadata?.getLong(MediaMetadataCompat.METADATA_KEY_DURATION)?.takeIf { it > 0 }
                                        ?: getSafeLong(latestData, "durationMs", 0L)
                                    action(
                                        newController.transportControls,
                                        liveIsPlaying(newController),
                                        livePos,
                                        liveDur
                                    )
                                    onDispatched?.invoke()
                                } else {
                                    onFailed?.invoke()
                                    fallbackKeyCode?.let { sendExplicitMediaButton(appContext, it) }
                                    try { localBrowser?.disconnect() } catch (e: Throwable) { Log.d("NowPlayingWidget", "localBrowser disconnect failed (no controller)", e) }
                                }
                            }
                        } catch (e: Throwable) {
                            Log.w("NowPlayingWidget", "onConnected action dispatch failed", e)
                            onFailed?.invoke()
                            fallbackKeyCode?.let { sendExplicitMediaButton(appContext, it) }
                            synchronized(mediaBrowserLock) {
                                try { localBrowser?.disconnect() } catch (de: Throwable) { Log.d("NowPlayingWidget", "localBrowser disconnect failed after error", de) }
                            }
                        }
                    }

                    override fun onConnectionSuspended() {
                        timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
                        synchronized(mediaBrowserLock) {
                            if (cachedMediaBrowser === localBrowser) {
                                try { cachedMediaBrowser?.disconnect() } catch (e: Throwable) { Log.d("NowPlayingWidget", "cachedMediaBrowser disconnect failed on suspend", e) }
                                cachedMediaBrowser = null
                                cachedMediaController = null
                            } else {
                                try { localBrowser?.disconnect() } catch (e: Throwable) { Log.d("NowPlayingWidget", "localBrowser disconnect failed on suspend", e) }
                            }
                        }
                    }

                    override fun onConnectionFailed() {
                        timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
                        if (!actionExecuted.compareAndSet(false, true)) return
                        synchronized(mediaBrowserLock) {
                            try { localBrowser?.disconnect() } catch (e: Throwable) { Log.d("NowPlayingWidget", "localBrowser disconnect failed on connection failure", e) }
                        }
                        onFailed?.invoke()
                        fallbackKeyCode?.let { sendExplicitMediaButton(appContext, it) }
                    }
                }

                synchronized(mediaBrowserLock) {
                    try { cachedMediaBrowser?.disconnect() } catch (e: Throwable) { Log.d("NowPlayingWidget", "cachedMediaBrowser disconnect failed before reconnect", e) }
                    cachedMediaBrowser = null
                    cachedMediaController = null

                    localBrowser = MediaBrowserCompat(
                        appContext,
                        ComponentName(appContext, "com.ryanheise.audioservice.AudioService"),
                        connectionCallback,
                        null
                    )
                    localBrowser.connect()
                }

                timeoutRunnable = Runnable {
                    if (!actionExecuted.compareAndSet(false, true)) return@Runnable
                    synchronized(mediaBrowserLock) {
                        try { localBrowser?.disconnect() } catch (e: Throwable) { Log.d("NowPlayingWidget", "localBrowser disconnect failed on timeout", e) }
                        if (cachedMediaBrowser == localBrowser) {
                            cachedMediaBrowser = null
                            cachedMediaController = null
                        }
                    }
                    onFailed?.invoke()
                    fallbackKeyCode?.let { sendExplicitMediaButton(appContext, it) }
                }
                mainHandler.postDelayed(timeoutRunnable, timeoutMs)
            } catch (_: Throwable) {
                onFailed?.invoke()
                fallbackKeyCode?.let { sendExplicitMediaButton(context, it) }
            }
        }

        private fun getSafeLong(prefs: SharedPreferences, key: String, default: Long = 0L): Long {
            val v = try { prefs.all[key] } catch (_: Throwable) { null } ?: return default
            return when (v) {
                is Number -> v.toLong()
                is String -> v.toLongOrNull() ?: default
                is Boolean -> if (v) 1L else 0L
                else -> default
            }
        }

        private fun getSafeBoolean(prefs: SharedPreferences, key: String, default: Boolean = false): Boolean {
            val v = prefs.all[key] ?: return default
            return when (v) {
                is Boolean -> v
                is String -> v.toBoolean()
                is Number -> v.toInt() != 0
                else -> default
            }
        }

        private fun getSafeString(prefs: SharedPreferences, key: String, default: String? = null): String? {
            val v = prefs.all[key] ?: return default
            val s = v.toString()
            return if (s.isEmpty()) default else s
        }

        /// C-11: same shape as the app's shared Dart formatter (`Formatters`
        /// .formatDuration): `m:ss` below an hour, `h:mm:ss` with zero-padded
        /// minutes/seconds above it. The old copy rendered 75:30 for long tracks.
        fun formatMs(ms: Long): String {
            if (ms <= 0) return "0:00"
            val totalSeconds = ms / 1000
            val hours = totalSeconds / 3600
            val minutes = (totalSeconds % 3600) / 60
            val seconds = totalSeconds % 60
            return if (hours > 0) {
                "$hours:${minutes.toString().padStart(2, '0')}:${seconds.toString().padStart(2, '0')}"
            } else {
                "$minutes:${seconds.toString().padStart(2, '0')}"
            }
        }

        private fun pushRemoteViews(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            data: SharedPreferences,
            isProgressOnly: Boolean,
            predecodedBitmap: Bitmap? = null
        ) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val viewsTiny = createPopulatedRemoteViews(context, R.layout.widget_now_playing_tiny, data, 44, isProgressOnly, predecodedBitmap)
                val viewsCompact = createPopulatedRemoteViews(context, R.layout.widget_now_playing_compact, data, 44, isProgressOnly, predecodedBitmap)
                val viewsSmall = createPopulatedRemoteViews(context, R.layout.widget_now_playing, data, 56, isProgressOnly, predecodedBitmap)
                val viewsMedium = createPopulatedRemoteViews(context, R.layout.widget_now_playing_medium, data, 68, isProgressOnly, predecodedBitmap)
                val viewsLarge = createPopulatedRemoteViews(context, R.layout.widget_now_playing_large, data, 88, isProgressOnly, predecodedBitmap)
                val viewMapping = mapOf(
                    SizeF(140f, 60f) to viewsTiny,
                    SizeF(250f, 60f) to viewsCompact,
                    SizeF(250f, 110f) to viewsSmall,
                    SizeF(250f, 170f) to viewsMedium,
                    SizeF(250f, 250f) to viewsLarge
                )
                val remoteViews = RemoteViews(viewMapping)
                appWidgetManager.updateAppWidget(appWidgetId, remoteViews)
            } else {
                val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
                val minHeight = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0) ?: 0
                val minWidth = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
                val (layoutId, artDp) = when {
                    minWidth < 250 -> Pair(R.layout.widget_now_playing_tiny, 44)
                    minHeight >= 250 -> Pair(R.layout.widget_now_playing_large, 88)
                    minHeight >= 170 -> Pair(R.layout.widget_now_playing_medium, 68)
                    minHeight >= 110 && minWidth >= 250 -> Pair(R.layout.widget_now_playing, 56)
                    else -> Pair(R.layout.widget_now_playing_compact, 44)
                }
                val views = createPopulatedRemoteViews(context, layoutId, data, artDp, isProgressOnly, predecodedBitmap)
                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            isProgressOnly: Boolean = false
        ) {
            try {
                val data = HomeWidgetPlugin.getData(context)
                // The caller's decision is honoured only when the cached bitmap it
                // relies on is actually usable; otherwise fall back to a full render.
                val cached = cachedArtworkBitmap
                val progressOnly = isProgressOnly && cached != null && !cached.isRecycled

                pushRemoteViews(context, appWidgetManager, appWidgetId, data, progressOnly)

                val artworkPath = getSafeString(data, "artwork")
                if (!progressOnly && !artworkPath.isNullOrEmpty()) {
                    val appContext = context.applicationContext ?: context
                    val cachedSamePath = cachedArtworkPath == artworkPath && cached != null && !cached.isRecycled
                    artworkExecutor.execute {
                        val decoded = getOrDecodeArtworkBitmap(appContext, artworkPath) ?: return@execute
                        if (decoded.isRecycled) return@execute
                        if (cachedSamePath && decoded === cached) return@execute
                        updateHandler.post {
                            try {
                                if (decoded.isRecycled) return@post
                                val latestData = HomeWidgetPlugin.getData(appContext)
                                if (getSafeString(latestData, "artwork") != artworkPath) return@post
                                val mgr = AppWidgetManager.getInstance(appContext)
                                pushRemoteViews(appContext, mgr, appWidgetId, latestData, false, decoded)
                            } catch (e: Throwable) {
                                Log.w("NowPlayingWidget", "async artwork widget push failed", e)
                            }
                        }
                    }
                }

                if (!progressOnly) {
                    val version = getSafeLong(data, "contentVersion", -1L)
                    if (version >= 0L) {
                        renderedContentVersions[appWidgetId] = version
                    } else {
                        renderedContentVersions.remove(appWidgetId)
                    }
                }
            } catch (e: Throwable) {
                android.util.Log.e("NowPlayingWidget", "Widget update failed, recovering with fallback views", e)
                // W3: Self-healing fallback on IllegalStateException / Oplus widget crash
                try {
                    cachedArtworkBitmap = null
                    cachedArtworkPath = null
                    cachedArtworkMtime = 0L
                    renderedContentVersions.remove(appWidgetId)

                    val fallbackViews = RemoteViews(context.packageName, R.layout.widget_now_playing).apply {
                        val data = HomeWidgetPlugin.getData(context)
                        val title = getSafeString(data, "title")
                        val artist = getSafeString(data, "artist")
                        setTextViewText(
                            R.id.widget_title,
                            if (title.isNullOrBlank()) context.getString(R.string.app_name) else title
                        )
                        setTextViewText(
                            R.id.widget_artist,
                            if (artist.isNullOrBlank()) context.getString(R.string.widget_nothing_playing) else artist
                        )
                        setImageViewResource(R.id.widget_artwork, R.mipmap.launcher_icon)
                    }
                    appWidgetManager.updateAppWidget(appWidgetId, fallbackViews)
                } catch (e: Throwable) {
                    Log.w("NowPlayingWidget", "fallback widget update failed", e)
                }
            }
        }

        internal fun createPopulatedRemoteViews(
            context: Context,
            layoutId: Int,
            data: SharedPreferences,
            targetArtDp: Int,
            isProgressOnly: Boolean = false,
            predecodedBitmap: Bitmap? = null
        ): RemoteViews {
            val views = RemoteViews(context.packageName, layoutId)

            // ---- Progress & Transport (always updated) ----
            val duration = getSafeLong(data, "durationMs", 0L)
            val position = getSafeLong(data, "positionMs", 0L).coerceAtLeast(0L)
            if (duration > 0) {
                views.setViewVisibility(R.id.widget_progress_container, View.VISIBLE)
                views.setViewVisibility(R.id.widget_times_row, View.VISIBLE)
                val max = 1000
                val prog = ((position.toDouble() / duration.toDouble()) * max).toInt().coerceIn(0, max)
                views.setProgressBar(R.id.widget_progress, max, prog, false)
                views.setTextViewText(R.id.widget_elapsed, formatMs(position))
                views.setTextViewText(R.id.widget_duration, formatMs(duration))
            } else {
                views.setViewVisibility(R.id.widget_progress_container, View.GONE)
                views.setViewVisibility(R.id.widget_times_row, View.GONE)
            }

            val isPlaying = getSafeBoolean(data, "isPlaying", false)
            views.setImageViewResource(
                R.id.btn_play_pause,
                if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
            )
            views.setContentDescription(
                R.id.btn_play_pause,
                context.getString(if (isPlaying) R.string.widget_pause else R.string.widget_play)
            )

            // C-4 progress-only tick: `updateAppWidget()` REPLACES the widget's
            // RemoteViews wholesale (only `partiallyUpdateAppWidget()` merges a
            // diff onto the previous ones), so a RemoteViews handed to it must be
            // a *complete* description of the widget. Returning early here left
            // out the title/artist text, favourite/shuffle/repeat icons and —
            // critically — every click PendingIntent, so ~1s into playback the
            // transport buttons went dead and the labels blanked until the next
            // full render. We therefore keep populating everything below; the only
            // progress-only shortcut is reusing the already-decoded artwork bitmap
            // (see the artwork section) to skip the disk decode.

            // ---- Text (Title & Artist) ----
            val title = getSafeString(data, "title")
            val artist = getSafeString(data, "artist")
            views.setTextViewText(
                R.id.widget_title,
                if (title.isNullOrBlank()) context.getString(R.string.app_name) else title
            )
            views.setTextViewText(
                R.id.widget_artist,
                if (artist.isNullOrBlank()) context.getString(R.string.widget_nothing_playing) else artist
            )

            // ---- Album (for Medium & Large Layouts) ----
            val album = getSafeString(data, "album")
            if (layoutId == R.layout.widget_now_playing_medium || layoutId == R.layout.widget_now_playing_large) {
                if (!album.isNullOrBlank() && album != "Unknown Album") {
                    views.setTextViewText(R.id.widget_album, album)
                    views.setViewVisibility(R.id.widget_album, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.widget_album, View.GONE)
                }
            }

            // ---- Up Next Queue Preview (for Large Layout) ----
            if (layoutId == R.layout.widget_now_playing_large) {
                val nextTrack0 = getSafeString(data, "nextTrack0")
                val nextTrack1 = getSafeString(data, "nextTrack1")
                val nextTrack2 = getSafeString(data, "nextTrack2")

                if (!nextTrack0.isNullOrBlank()) {
                    views.setTextViewText(R.id.widget_next_track_0, "1. $nextTrack0")
                    views.setViewVisibility(R.id.widget_next_track_0, View.VISIBLE)
                } else {
                    views.setTextViewText(
                        R.id.widget_next_track_0,
                        context.getString(R.string.widget_no_upcoming_tracks)
                    )
                    views.setViewVisibility(R.id.widget_next_track_0, View.VISIBLE)
                }

                if (!nextTrack1.isNullOrBlank()) {
                    views.setTextViewText(R.id.widget_next_track_1, "2. $nextTrack1")
                    views.setViewVisibility(R.id.widget_next_track_1, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.widget_next_track_1, View.GONE)
                }

                if (!nextTrack2.isNullOrBlank()) {
                    views.setTextViewText(R.id.widget_next_track_2, "3. $nextTrack2")
                    views.setViewVisibility(R.id.widget_next_track_2, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.widget_next_track_2, View.GONE)
                }

                views.setViewVisibility(R.id.widget_queue_container, View.VISIBLE)
            }

            // ---- Favorite ----
            val isFavorite = getSafeBoolean(data, "isFavorite", false)
            views.setImageViewResource(
                R.id.widget_favorite,
                if (isFavorite) R.drawable.ic_widget_heart_filled else R.drawable.ic_widget_heart
            )
            views.setContentDescription(
                R.id.widget_favorite,
                context.getString(if (isFavorite) R.string.widget_favorite_remove else R.string.widget_favorite_add)
            )

            // ---- Shuffle / Repeat indicators ----
            val isShuffle = getSafeBoolean(data, "isShuffle", false)
            views.setContentDescription(
                R.id.widget_shuffle,
                context.getString(if (isShuffle) R.string.widget_shuffle_disable else R.string.widget_shuffle_enable)
            )
            if (layoutId == R.layout.widget_now_playing) {
                views.setViewVisibility(R.id.widget_shuffle, if (isShuffle) View.VISIBLE else View.GONE)
                views.setImageViewResource(R.id.widget_shuffle, R.drawable.ic_widget_shuffle)
            } else if (layoutId != R.layout.widget_now_playing_compact && layoutId != R.layout.widget_now_playing_tiny) {
                views.setViewVisibility(R.id.widget_shuffle, View.VISIBLE)
                views.setImageViewResource(
                    R.id.widget_shuffle,
                    if (isShuffle) R.drawable.ic_widget_shuffle else R.drawable.ic_widget_shuffle_off
                )
            }

            val repeatMode = getSafeString(data, "repeatMode", "off") ?: "off"
            val repeatDesc = when (repeatMode) {
                "one" -> context.getString(R.string.widget_repeat_one)
                "all" -> context.getString(R.string.widget_repeat_all)
                else -> context.getString(R.string.widget_repeat_off)
            }
            views.setContentDescription(R.id.widget_repeat, repeatDesc)
            if (layoutId == R.layout.widget_now_playing) {
                views.setViewVisibility(R.id.widget_repeat, if (repeatMode != "off") View.VISIBLE else View.GONE)
                views.setImageViewResource(
                    R.id.widget_repeat,
                    if (repeatMode == "one") R.drawable.ic_widget_repeat_one else R.drawable.ic_widget_repeat
                )
            } else if (layoutId != R.layout.widget_now_playing_compact && layoutId != R.layout.widget_now_playing_tiny) {
                views.setViewVisibility(R.id.widget_repeat, View.VISIBLE)
                views.setImageViewResource(
                    R.id.widget_repeat,
                    when (repeatMode) {
                        "one" -> R.drawable.ic_widget_repeat_one
                        "all" -> R.drawable.ic_widget_repeat
                        else -> R.drawable.ic_widget_repeat_off
                    }
                )
            }

            // ---- Artwork ----
            // Never decode artwork on the main thread: reuse a valid in-memory or
            // pre-decoded bitmap immediately while background decode refreshes.
            val artworkPath = getSafeString(data, "artwork")
            val cachedBmp = cachedArtworkBitmap
            val bmp = when {
                predecodedBitmap != null && !predecodedBitmap.isRecycled -> predecodedBitmap
                !artworkPath.isNullOrEmpty() &&
                    cachedBmp != null &&
                    !cachedBmp.isRecycled -> cachedBmp
                isProgressOnly && cachedBmp != null && !cachedBmp.isRecycled -> cachedBmp
                else -> null
            }
            if (bmp != null && !bmp.isRecycled) {
                views.setImageViewBitmap(R.id.widget_artwork, bmp)
            } else {
                views.setImageViewResource(R.id.widget_artwork, R.mipmap.launcher_icon)
            }

            // ---- App Opening Intents (Artwork, Title area & Queue Area) ----
            val openAppIntent = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse("pulsrWidget://open")
            )
            views.setOnClickPendingIntent(R.id.widget_artwork, openAppIntent)
            views.setOnClickPendingIntent(R.id.widget_info_area, openAppIntent)
            if (layoutId == R.layout.widget_now_playing_large) {
                views.setOnClickPendingIntent(R.id.widget_queue_container, openAppIntent)
            }

            // ---- Background Actions (Exclusively targeted to Pulsr) ----
            views.setOnClickPendingIntent(
                R.id.btn_play_pause,
                createBroadcastPendingIntent(context, ACTION_PLAY_PAUSE, 101)
            )
            views.setOnClickPendingIntent(
                R.id.btn_prev,
                createBroadcastPendingIntent(context, ACTION_PREV, 102)
            )
            views.setOnClickPendingIntent(
                R.id.btn_next,
                createBroadcastPendingIntent(context, ACTION_NEXT, 103)
            )
            views.setOnClickPendingIntent(
                R.id.btn_rewind,
                createBroadcastPendingIntent(context, ACTION_REWIND, 104)
            )
            views.setOnClickPendingIntent(
                R.id.btn_forward,
                createBroadcastPendingIntent(context, ACTION_FORWARD, 105)
            )
            views.setOnClickPendingIntent(
                R.id.widget_favorite,
                createBroadcastPendingIntent(context, ACTION_FAVORITE, 106)
            )
            views.setOnClickPendingIntent(
                R.id.widget_shuffle,
                createBroadcastPendingIntent(context, ACTION_SHUFFLE, 107)
            )
            views.setOnClickPendingIntent(
                R.id.widget_repeat,
                createBroadcastPendingIntent(context, ACTION_REPEAT, 108)
            )

            // ---- 10 Granular Slider Seek Tap Zones (10% steps) ----
            if (layoutId != R.layout.widget_now_playing_compact && layoutId != R.layout.widget_now_playing_tiny) {
                val seekViews = intArrayOf(
                    R.id.btn_seek_01, R.id.btn_seek_02, R.id.btn_seek_03, R.id.btn_seek_04, R.id.btn_seek_05,
                    R.id.btn_seek_06, R.id.btn_seek_07, R.id.btn_seek_08, R.id.btn_seek_09, R.id.btn_seek_10
                )
                for (i in seekViews.indices) {
                    val percent = (i + 1) * 10
                    views.setContentDescription(
                        seekViews[i],
                        context.getString(R.string.widget_seek_to, percent)
                    )
                    val ratio = ((i + 1).toFloat() / seekViews.size.toFloat()).coerceIn(0.01f, 0.99f)
                    views.setOnClickPendingIntent(
                        seekViews[i],
                        createSeekPendingIntent(context, ratio, 300 + i)
                    )
                }
                // H-13: Wire elapsed timestamp as 0% seek zone
                views.setContentDescription(R.id.widget_elapsed, context.getString(R.string.widget_seek_to, 0))
                views.setOnClickPendingIntent(
                    R.id.widget_elapsed,
                    createSeekPendingIntent(context, 0.0f, 320)
                )
            }

            return views
        }

        private fun createBroadcastPendingIntent(context: Context, actionName: String, requestCode: Int): PendingIntent {
            val intent = Intent(context, NowPlayingWidget::class.java).apply {
                action = actionName
                putExtra(EXTRA_WIDGET_TOKEN, getWidgetToken(context))
                `package` = context.packageName
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }

        private fun createSeekPendingIntent(context: Context, ratio: Float, requestCode: Int): PendingIntent {
            val intent = Intent(context, NowPlayingWidget::class.java).apply {
                action = ACTION_SEEK_RATIO
                putExtra(EXTRA_RATIO, ratio)
                putExtra(EXTRA_WIDGET_TOKEN, getWidgetToken(context))
                `package` = context.packageName
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }

        @Synchronized
        private fun getOrDecodeArtworkBitmap(context: Context, artworkPath: String): Bitmap? {
            try {
                val file = File(artworkPath)
                if (!file.exists() || file.length() <= 0L || file.length() > 15 * 1024 * 1024) {
                    return null
                }
                val mtime = file.lastModified()
                val cached = cachedArtworkBitmap
                if (cachedArtworkPath == artworkPath && cachedArtworkMtime == mtime && cached != null && !cached.isRecycled) {
                    return cached
                }

                val targetPx = UNIFIED_ART_TARGET_PX
                val boundsOptions = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(artworkPath, boundsOptions)
                if (boundsOptions.outWidth <= 0 || boundsOptions.outHeight <= 0) return null

                var sampleSize = 1
                while ((boundsOptions.outWidth / sampleSize) > targetPx * 2 ||
                       (boundsOptions.outHeight / sampleSize) > targetPx * 2) {
                    sampleSize *= 2
                }

                val decodeOptions = BitmapFactory.Options().apply {
                    inSampleSize = sampleSize
                    inPreferredConfig = Bitmap.Config.ARGB_8888
                }
                val rawBitmap = BitmapFactory.decodeFile(artworkPath, decodeOptions) ?: return null
                val scaled = if (rawBitmap.width != targetPx || rawBitmap.height != targetPx) {
                    val sb = Bitmap.createScaledBitmap(rawBitmap, targetPx, targetPx, true)
                    if (sb !== rawBitmap) rawBitmap.recycle()
                    sb
                } else {
                    rawBitmap
                }

                // Scale radius proportionally to the fixed bitmap dimension so
                // high-DPI screens do not over-round the 192px widget artwork.
                val cornerRadiusPx = targetPx * (16f / 192f)
                val rounded = getRoundedCornerBitmap(scaled, cornerRadiusPx)
                if (rounded !== scaled) scaled.recycle()

                cachedArtworkBitmap = rounded
                cachedArtworkPath = artworkPath
                cachedArtworkMtime = mtime
                return rounded
            } catch (e: Throwable) {
                android.util.Log.e("NowPlayingWidget", "Error decoding artwork bitmap", e)
                return null
            }
        }

        private fun getRoundedCornerBitmap(bitmap: Bitmap, cornerRadiusPx: Float): Bitmap {
            return try {
                if (bitmap.isRecycled) return bitmap
                val output = Bitmap.createBitmap(bitmap.width, bitmap.height, bitmap.config ?: Bitmap.Config.ARGB_8888)
                val canvas = Canvas(output)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG)
                val rect = Rect(0, 0, bitmap.width, bitmap.height)
                val rectF = RectF(rect)
                canvas.drawRoundRect(rectF, cornerRadiusPx, cornerRadiusPx, paint)
                paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
                canvas.drawBitmap(bitmap, rect, rect, paint)
                output
            } catch (_: Throwable) {
                bitmap
            }
        }
    }
}
