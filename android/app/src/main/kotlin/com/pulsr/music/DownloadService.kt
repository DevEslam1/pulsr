package com.pulsr.music

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import android.util.Log

/**
 * B-07 fix: Foreground Service for downloads (dataSync).
 *
 * Keeps YouTube downloads alive when the app is backgrounded, screen-off, or under
 * Doze/App Standby. Without this, WAKE_LOCK alone does not prevent the Android 12+
 * freezer from stalling the Dart HttpClient. Uses typed FGS dataSync (Android 14+).
 *
 * Features:
 * - Persistent notification with progress, pause/resume & cancel actions
 * - Ongoing grouping for concurrent downloads (max 3)
 * - Auto-stop when queue drains or after idle timeout
 * - Integrates with DownloadRepositoryImpl via YtDownloadPlugin MethodChannel calls
 */
class DownloadService : Service() {

    companion object {
        private const val TAG = "DownloadService"
        private const val CHANNEL_ID = "pulsr_downloads"
        private const val NOTIFICATION_ID = 9401
        const val ACTION_START = "com.pulsr.music.download.START"
        const val ACTION_UPDATE = "com.pulsr.music.download.UPDATE"
        const val ACTION_CANCEL = "com.pulsr.music.download.CANCEL"
        const val ACTION_STOP = "com.pulsr.music.download.STOP"
        const val ACTION_RELEASE = "com.pulsr.music.download.RELEASE"

        /** Notification-initiated pause/resume: invoke the Dart listeners (C-7). */
        const val ACTION_PAUSE = "com.pulsr.music.download.PAUSE"
        const val ACTION_RESUME = "com.pulsr.music.download.RESUME"

        /**
         * Dart-initiated pause/resume: refresh the notification only. Kept apart
         * from ACTION_PAUSE/ACTION_RESUME so mirroring the state back from Dart
         * cannot re-enter the Dart listeners.
         */
        const val ACTION_SET_PAUSED = "com.pulsr.music.download.SET_PAUSED"

        const val EXTRA_TITLE = "title"
        const val EXTRA_PROGRESS = "progress"
        const val EXTRA_VIDEO_ID = "videoId"
        const val EXTRA_PAUSED = "paused"
        const val EXTRA_CANCEL_ALL = "cancelAll"
        // Optional byte counters; callers that know them get a live transfer
        // rate in the notification. Omitted by older Dart callers.
        const val EXTRA_DOWNLOADED_BYTES = "downloadedBytes"
        const val EXTRA_TOTAL_BYTES = "totalBytes"

        private const val REQUEST_CODE_OPEN = 1001
        private const val REQUEST_CODE_CANCEL = 1002
        private const val REQUEST_CODE_PAUSE = 1003
        private const val REQUEST_CODE_RESUME = 1004
        private const val TIMEOUT_NOTIFICATION_ID = 9402

        /**
         * How long an empty job map may keep the foreground service alive.
         * The scheduler in Dart starts the next queued transfer immediately
         * after one finishes, but removing the finished job at 100% used to
         * tear the service down in that gap — and restarting an FGS from the
         * background can be refused on Android 12+. A short grace period,
         * cancelled by the next ACTION_START, closes the gap without leaving a
         * finished notification behind.
         */
        private const val IDLE_STOP_GRACE_MS = 5000L

        private val cancelledListeners = java.util.concurrent.CopyOnWriteArrayList<(String) -> Unit>()
        private val pausedListeners = java.util.concurrent.CopyOnWriteArrayList<(String) -> Unit>()
        private val resumedListeners = java.util.concurrent.CopyOnWriteArrayList<(String) -> Unit>()
        private val completedListeners = java.util.concurrent.CopyOnWriteArrayList<(String) -> Unit>()
        private val degradedListeners = java.util.concurrent.CopyOnWriteArrayList<(String) -> Unit>()

        // Legacy single-listener slots preserved alongside multi-listener registries.
        @Volatile var onDownloadCancelledListener: ((String) -> Unit)? = null
        @Volatile var onDownloadPausedListener: ((String) -> Unit)? = null
        @Volatile var onDownloadResumedListener: ((String) -> Unit)? = null
        @Volatile var onDownloadCompletedListener: ((String) -> Unit)? = null

        @Volatile
        private var activeInstance: DownloadService? = null
        private val companionHandler = android.os.Handler(android.os.Looper.getMainLooper())

        /**
         * C-9: raised when foreground coverage could not be obtained or kept, so
         * the transfer continues without FGS protection. Forwarded by
         * YtDownloadPlugin to Dart, which surfaces it to the user.
         */
        @Volatile var onDownloadDegradedListener: ((String) -> Unit)? = null

        fun addDownloadCancelledListener(listener: (String) -> Unit) {
            cancelledListeners.addIfAbsent(listener)
        }

        fun removeDownloadCancelledListener(listener: (String) -> Unit) {
            cancelledListeners.remove(listener)
        }

        fun addDownloadPausedListener(listener: (String) -> Unit) {
            pausedListeners.addIfAbsent(listener)
        }

        fun removeDownloadPausedListener(listener: (String) -> Unit) {
            pausedListeners.remove(listener)
        }

        fun addDownloadResumedListener(listener: (String) -> Unit) {
            resumedListeners.addIfAbsent(listener)
        }

        fun removeDownloadResumedListener(listener: (String) -> Unit) {
            resumedListeners.remove(listener)
        }

        fun addDownloadCompletedListener(listener: (String) -> Unit) {
            completedListeners.addIfAbsent(listener)
        }

        fun removeDownloadCompletedListener(listener: (String) -> Unit) {
            completedListeners.remove(listener)
        }

        fun addDownloadDegradedListener(listener: (String) -> Unit) {
            degradedListeners.addIfAbsent(listener)
        }

        fun removeDownloadDegradedListener(listener: (String) -> Unit) {
            degradedListeners.remove(listener)
        }

        private fun dispatchListener(
            legacy: ((String) -> Unit)?,
            registry: java.util.concurrent.CopyOnWriteArrayList<(String) -> Unit>,
            payload: String,
        ) {
            legacy?.let {
                try { it(payload) } catch (e: Exception) { Log.d(TAG, "legacy listener threw", e) }
            }
            for (listener in registry) {
                try { listener(payload) } catch (e: Exception) { Log.d(TAG, "listener threw", e) }
            }
        }

        /**
         * Timeout-paused ids that survive [stopForegroundAndSelf]/[onDestroy].
         * onTimeout() must stop the service (Android 15 dataSync budget), which
         * wipes instance maps — without this, the "paused" mark fired to Dart
         * would be lost to any later native read. Dart remains the owner of
         * pause state; this only lets the next service instance know the job
         * was timeout-paused. Guarded by its own monitor (synchronizedSet).
         */
        val timeoutPausedIds: MutableSet<String> =
            java.util.Collections.synchronizedSet(mutableSetOf<String>())

        private const val TOMBSTONE_MAX_ENTRIES = 64
        internal const val TOMBSTONE_TTL_MS = 30_000L
        internal var tombstoneNowMs: () -> Long = { android.os.SystemClock.elapsedRealtime() }
        private val tombstoneLock = Any()
        private val tombstones = object : LinkedHashMap<String, Long>(TOMBSTONE_MAX_ENTRIES + 1, 0.75f, false) {
            override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Long>?): Boolean =
                size > TOMBSTONE_MAX_ENTRIES
        }

        private fun pruneExpiredTombstonesLocked(now: Long) {
            val iterator = tombstones.entries.iterator()
            while (iterator.hasNext()) {
                val recordedAt = iterator.next().value
                if (now - recordedAt > TOMBSTONE_TTL_MS || now < recordedAt) {
                    iterator.remove()
                }
            }
        }

        internal fun recordTombstone(videoId: String) {
            val now = tombstoneNowMs()
            synchronized(tombstoneLock) {
                pruneExpiredTombstonesLocked(now)
                tombstones.remove(videoId)
                tombstones[videoId] = now
            }
        }

        internal fun clearTombstone(videoId: String) {
            synchronized(tombstoneLock) {
                tombstones.remove(videoId)
            }
        }

        internal fun isTombstoned(videoId: String): Boolean {
            val now = tombstoneNowMs()
            synchronized(tombstoneLock) {
                pruneExpiredTombstonesLocked(now)
                val recordedAt = tombstones[videoId] ?: return false
                if (now - recordedAt > TOMBSTONE_TTL_MS || now < recordedAt) {
                    tombstones.remove(videoId)
                    return false
                }
                return true
            }
        }

        internal fun clearTombstonesForTesting() {
            synchronized(tombstoneLock) {
                tombstones.clear()
            }
        }

        private fun notifyDegraded(context: Context, stage: String, cause: Throwable?) {
            android.util.Log.w(TAG, "Download continues without foreground protection ($stage)", cause)
            dispatchListener(onDownloadDegradedListener, degradedListeners, stage)
        }

        fun start(context: Context, videoId: String, title: String) {
            val appContext = context.applicationContext ?: context
            val intent = Intent(appContext, DownloadService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_VIDEO_ID, videoId)
                putExtra(EXTRA_TITLE, title)
            }
            // Android 12+ throws ForegroundServiceStartNotAllowedException when
            // starting an FGS from the background. Never let that crash the app;
            // the Dart side falls back to a WorkManager-safe path.
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    appContext.startForegroundService(intent)
                } else {
                    appContext.startService(intent)
                }
            } catch (e: Exception) {
                // C-9: the old code swallowed both failures, so a download could
                // run (or die) with no foreground coverage and no indication.
                notifyDegraded(appContext, "start", e)
                val blockedByBackgroundPolicy =
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        e is android.app.ForegroundServiceStartNotAllowedException
                if (!blockedByBackgroundPolicy) {
                    try {
                        appContext.startService(intent)
                    } catch (e2: Exception) {
                        notifyDegraded(appContext, "service", e2)
                    }
                }
            }
        }

        fun updateProgress(
            context: Context,
            videoId: String,
            title: String,
            progress: Int,
            downloadedBytes: Long = -1L,
            totalBytes: Long = -1L
        ) {
            val live = activeInstance
            if (live != null) {
                companionHandler.post {
                    if (activeInstance === live) {
                        live.handleProgressUpdate(videoId, title, progress, downloadedBytes, totalBytes)
                    }
                }
                return
            }
            val appContext = context.applicationContext ?: context
            val intent = Intent(appContext, DownloadService::class.java).apply {
                action = ACTION_UPDATE
                putExtra(EXTRA_VIDEO_ID, videoId)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_PROGRESS, progress)
                if (downloadedBytes >= 0L) putExtra(EXTRA_DOWNLOADED_BYTES, downloadedBytes)
                if (totalBytes >= 0L) putExtra(EXTRA_TOTAL_BYTES, totalBytes)
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    appContext.startForegroundService(intent)
                } else {
                    appContext.startService(intent)
                }
            } catch (e: IllegalStateException) {
                // Background start blocked when service isn't live; drop safely.
                Log.w(TAG, "startForegroundService blocked in background", e)
            } catch (e: SecurityException) {
                Log.w(TAG, "startForegroundService denied", e)
            }
        }

        /** C-7: mirror an in-app pause/resume into the ongoing notification. */
        fun setPaused(context: Context, videoId: String, paused: Boolean) {
            val live = activeInstance
            if (live != null) {
                companionHandler.post {
                    if (activeInstance === live) {
                        live.handleSetPaused(videoId, paused)
                    }
                }
                return
            }
            val appContext = context.applicationContext ?: context
            val intent = Intent(appContext, DownloadService::class.java).apply {
                action = ACTION_SET_PAUSED
                putExtra(EXTRA_VIDEO_ID, videoId)
                putExtra(EXTRA_PAUSED, paused)
            }
            try {
                appContext.startService(intent)
            } catch (e: Exception) {
                Log.w(TAG, "startService failed for pause/resume", e)
            }
        }

        fun stop(context: Context) {
            val live = activeInstance
            if (live != null) {
                companionHandler.post {
                    if (activeInstance === live) {
                        live.handleStop(null)
                    }
                }
                return
            }
            val appContext = context.applicationContext ?: context
            val intent = Intent(appContext, DownloadService::class.java).apply {
                action = ACTION_STOP
            }
            try {
                appContext.startService(intent)
            } catch (e: Exception) {
                Log.w(TAG, "startService failed for stop", e)
            }
        }

        /**
         * C-05: Release a failed/cancelled job's slot without marking it completed (no 100%).
         */
        fun releaseJob(context: Context, videoId: String) {
            if (videoId.isBlank()) return
            val live = activeInstance
            if (live != null) {
                companionHandler.post {
                    if (activeInstance === live) {
                        live.handleReleaseJob(videoId)
                    }
                }
                return
            }
            val appContext = context.applicationContext ?: context
            val intent = Intent(appContext, DownloadService::class.java).apply {
                action = ACTION_RELEASE
                putExtra(EXTRA_VIDEO_ID, videoId)
            }
            try {
                appContext.startService(intent)
            } catch (e: Exception) {
                Log.w(TAG, "startService failed for release", e)
            }
        }
    }

    // Concurrent collections: onStartCommand is normally serialized on the main
    // thread, but binder/background callers and listener re-entry must never
    // throw ConcurrentModificationException during iteration (render/timeout).
    private var activeDownloads = java.util.concurrent.ConcurrentHashMap<String, Int>() // videoId -> progress 0..100
    private var downloadTitles = java.util.concurrent.ConcurrentHashMap<String, String>() // videoId -> title

    private data class SpeedState(val lastBytes: Long, val lastAt: Long, val bytesPerSecond: Double)
    private val speedStates = java.util.concurrent.ConcurrentHashMap<String, SpeedState>()
    private val pausedDownloads: MutableSet<String> = java.util.concurrent.ConcurrentHashMap.newKeySet<String>() // videoId
    private val indeterminateDownloads: MutableSet<String> = java.util.concurrent.ConcurrentHashMap.newKeySet<String>() // videoId with unknown total length
    @Volatile private var foregroundStarted = false
    @Volatile private var degraded = false
    private var lastStartId: Int = 0

    private val idleHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val idleStopRunnable = Runnable {
        if (activeDownloads.isEmpty()) stopForegroundAndSelf(lastStartId)
    }

    /** Defers teardown briefly so the next queued job can claim the service. */
    private fun scheduleIdleStop() {
        idleHandler.removeCallbacks(idleStopRunnable)
        idleHandler.postDelayed(idleStopRunnable, IDLE_STOP_GRACE_MS)
    }

    private fun cancelIdleStop() {
        idleHandler.removeCallbacks(idleStopRunnable)
    }

    override fun onCreate() {
        super.onCreate()
        activeInstance = this
        createChannel()
        // Restore timeout-paused marks wiped with the previous instance.
        pausedDownloads.addAll(timeoutPausedIds)
        try {
            DownloadChunkStateStore.purgeExpired(this)
        } catch (e: Exception) {
            Log.w(TAG, "purgeExpired chunk state failed", e)
        }
    }

    private fun handleProgressUpdate(
        vid: String,
        rawTitle: String?,
        rawProgress: Int,
        downloadedBytes: Long,
        totalBytes: Long = -1L,
    ) {
        if (isTombstoned(vid)) {
            if (activeDownloads.isEmpty()) scheduleIdleStop()
            return
        }
        val title = rawTitle?.takeIf { it.isNotBlank() }
            ?: getString(R.string.download_notification_default_title)
        val progress = rawProgress.coerceIn(0, 100)
        activeDownloads[vid] = progress
        downloadTitles[vid] = title
        when {
            totalBytes > 0L -> indeterminateDownloads.remove(vid)
            totalBytes == 0L -> indeterminateDownloads.add(vid)
            progress > 0 -> indeterminateDownloads.remove(vid)
        }
        if (downloadedBytes >= 0L) {
            val now = android.os.SystemClock.elapsedRealtime()
            val state = speedStates[vid]
            if (state == null || now <= state.lastAt) {
                speedStates[vid] = SpeedState(downloadedBytes, now, 0.0)
            } else {
                val deltaBytes = downloadedBytes - state.lastBytes
                val newBps = if (deltaBytes >= 0L) {
                    val instant = deltaBytes * 1000.0 / (now - state.lastAt).toDouble()
                    if (state.bytesPerSecond <= 0.0) {
                        instant
                    } else {
                        0.30 * instant + 0.70 * state.bytesPerSecond
                    }
                } else {
                    state.bytesPerSecond
                }
                speedStates[vid] = SpeedState(downloadedBytes, now, newBps)
            }
        }
        if (progress >= 100) {
            recordTombstone(vid)
            try { DownloadChunkStateStore.clearChunksForVideo(this, vid) } catch (e: Exception) { Log.w(TAG, "clearChunksForVideo failed on complete for $vid", e) }
            speedStates.remove(vid)
            activeDownloads.remove(vid)
            downloadTitles.remove(vid)
            pausedDownloads.remove(vid)
            indeterminateDownloads.remove(vid)
            timeoutPausedIds.remove(vid)
            dispatchListener(onDownloadCompletedListener, completedListeners, vid)
        }
        if (activeDownloads.isEmpty()) {
            scheduleIdleStop()
        } else {
            renderCurrentNotification(vid)
        }
    }

    private fun handleSetPaused(vid: String?, paused: Boolean) {
        if (vid != null && !isTombstoned(vid)) {
            if (paused) {
                pausedDownloads.add(vid)
                speedStates.remove(vid)
                runCatching { DownloadChunkStateStore.flushPending(this) }
            } else {
                pausedDownloads.remove(vid)
                timeoutPausedIds.remove(vid)
            }
            renderCurrentNotification(vid)
        }
    }

    private fun handleStop(videoId: String?) {
        cancelIdleStop()
        videoId?.let { recordTombstone(it) }
        for (id in activeDownloads.keys.toList()) {
            recordTombstone(id)
        }
        activeDownloads.clear()
        downloadTitles.clear()
        pausedDownloads.clear()
        indeterminateDownloads.clear()
        speedStates.clear()
        timeoutPausedIds.clear()
        stopForegroundAndSelf()
    }

    private fun handleReleaseJob(vid: String) {
        if (vid.isBlank()) return
        recordTombstone(vid)
        activeDownloads.remove(vid)
        downloadTitles.remove(vid)
        speedStates.remove(vid)
        pausedDownloads.remove(vid)
        indeterminateDownloads.remove(vid)
        timeoutPausedIds.remove(vid)
        if (activeDownloads.isEmpty()) {
            scheduleIdleStop()
        } else {
            renderCurrentNotification(null)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        lastStartId = startId
        when (intent?.action) {
            ACTION_START -> {
                degraded = false
                cancelIdleStop()
                val vid = intent.getStringExtra(EXTRA_VIDEO_ID)
                if (vid == null) {
                    // startForegroundService() requires startForeground() within
                    // ~5 s, even when the intent turns out to be malformed.
                    postPlaceholderAndStop()
                    return START_NOT_STICKY
                }
                val title = intent.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() }
                    ?: getString(R.string.download_notification_default_title)
                clearTombstone(vid)
                activeDownloads[vid] = 0
                downloadTitles[vid] = title
                speedStates.remove(vid)
                pausedDownloads.remove(vid)
                indeterminateDownloads.remove(vid)
                timeoutPausedIds.remove(vid)
                renderCurrentNotification(vid)
            }
            ACTION_UPDATE -> {
                val vid = intent.getStringExtra(EXTRA_VIDEO_ID)
                if (vid == null) {
                    if (!foregroundStarted) {
                        postPlaceholderAndStop()
                    }
                    return START_NOT_STICKY
                }
                if (!foregroundStarted && isTombstoned(vid)) {
                    postPlaceholderAndStop()
                    return START_NOT_STICKY
                }
                val title = intent.getStringExtra(EXTRA_TITLE)
                val progress = intent.getIntExtra(EXTRA_PROGRESS, 0)
                val downloadedBytes = intent.getLongExtra(EXTRA_DOWNLOADED_BYTES, -1L)
                val totalBytes = intent.getLongExtra(EXTRA_TOTAL_BYTES, -1L)
                handleProgressUpdate(vid, title, progress, downloadedBytes, totalBytes)
                if (!foregroundStarted && activeDownloads.isEmpty()) {
                    postPlaceholderAndStop()
                }
            }
            ACTION_CANCEL -> {
                if (intent.getBooleanExtra(EXTRA_CANCEL_ALL, false)) {
                    // Multi-job notification: one Cancel action cancels every
                    // active transfer and notifies the Dart engine per id.
                    val ids = activeDownloads.keys.toList()
                    intent.getStringExtra(EXTRA_VIDEO_ID)?.let { recordTombstone(it) }
                    activeDownloads.clear()
                    downloadTitles.clear()
                    pausedDownloads.clear()
                    indeterminateDownloads.clear()
                    speedStates.clear()
                    timeoutPausedIds.removeAll(ids.toSet())
                    for (id in ids) {
                        recordTombstone(id)
                        try { DownloadChunkStateStore.clearChunksForVideo(this, id) } catch (e: Exception) { Log.w(TAG, "clearChunksForVideo failed on cancelAll for $id", e) }
                        dispatchListener(onDownloadCancelledListener, cancelledListeners, id)
                    }
                    stopForegroundAndSelf()
                } else {
                    val vid = intent.getStringExtra(EXTRA_VIDEO_ID)
                    if (vid != null) {
                        recordTombstone(vid)
                        // Completed jobs are removed from activeDownloads but the
                        // notification can linger for a few seconds. Only forward a
                        // cancel that actually targeted a live job; otherwise a
                        // stale tap would delete the finished download and its row.
                        val wasActive = activeDownloads.remove(vid) != null
                        downloadTitles.remove(vid)
                        speedStates.remove(vid)
                        pausedDownloads.remove(vid)
                        indeterminateDownloads.remove(vid)
                        timeoutPausedIds.remove(vid)
                        try { DownloadChunkStateStore.clearChunksForVideo(this, vid) } catch (e: Exception) { Log.w(TAG, "clearChunksForVideo failed on release for $vid", e) }
                        if (wasActive) {
                            dispatchListener(onDownloadCancelledListener, cancelledListeners, vid)
                        }
                    }
                    if (activeDownloads.isEmpty()) {
                        stopForegroundAndSelf()
                    } else {
                        renderCurrentNotification(activeDownloads.keys.firstOrNull())
                    }
                }
            }
            ACTION_PAUSE -> {
                val vid = intent.getStringExtra(EXTRA_VIDEO_ID)
                if (vid != null && !isTombstoned(vid)) {
                    pausedDownloads.add(vid)
                    speedStates.remove(vid)
                    // Persist chunk offsets before the transfer goes dormant:
                    // process death while paused must not lose resumable state.
                    runCatching { DownloadChunkStateStore.flushPending(this) }
                    renderCurrentNotification(vid)
                    // C-7: the Dart engine owns the transfer; it performs the pause.
                    dispatchListener(onDownloadPausedListener, pausedListeners, vid)
                }
            }
            ACTION_RESUME -> {
                val vid = intent.getStringExtra(EXTRA_VIDEO_ID)
                if (vid != null && !isTombstoned(vid)) {
                    pausedDownloads.remove(vid)
                    timeoutPausedIds.remove(vid)
                    renderCurrentNotification(vid)
                    dispatchListener(onDownloadResumedListener, resumedListeners, vid)
                }
            }
            ACTION_SET_PAUSED -> {
                val vid = intent.getStringExtra(EXTRA_VIDEO_ID)
                val paused = intent.getBooleanExtra(EXTRA_PAUSED, false)
                handleSetPaused(vid, paused)
            }
            ACTION_RELEASE -> {
                intent.getStringExtra(EXTRA_VIDEO_ID)?.let { handleReleaseJob(it) }
            }
            ACTION_STOP -> {
                handleStop(intent.getStringExtra(EXTRA_VIDEO_ID))
            }
        }
        return START_NOT_STICKY
    }

    /**
     * Rebuilds the ongoing notification from the current maps and either promotes
     * the service to the foreground or refreshes the existing notification.
     */
    private fun renderCurrentNotification(preferredVid: String?) {
        if (activeDownloads.isEmpty()) {
            scheduleIdleStop()
            return
        }
        val vid = preferredVid?.takeIf { activeDownloads.containsKey(it) }
            ?: activeDownloads.keys.firstOrNull()
            ?: run {
                scheduleIdleStop()
                return
            }
        val single = activeDownloads.size == 1
        val title = if (single) {
            downloadTitles[vid] ?: getString(R.string.download_notification_downloads)
        } else {
            resources.getQuantityString(R.plurals.download_notification_count, activeDownloads.size, activeDownloads.size)
        }
        // A single job reports its own progress; several report their average.
        val progress = if (single) {
            activeDownloads[vid] ?: 0
        } else {
            activeDownloads.values.average().toInt()
        }
        // Pause/resume only makes sense for one identifiable download, except
        // when every job in the map is paused: then offering Resume on the
        // first paused job is the only way back without opening the app.
        val allPaused = activeDownloads.keys.all { pausedDownloads.contains(it) }
        val showTransport = single || allPaused
        val isPaused = pausedDownloads.contains(vid)
        val indeterminate = !isPaused && (
            (single && indeterminateDownloads.contains(vid)) ||
                (!single && activeDownloads.keys.all { indeterminateDownloads.contains(it) })
            )
        postNotification(title, progress, vid, isPaused, showTransport, indeterminate)
    }

    private fun postNotification(
        title: String,
        progress: Int,
        targetVideoId: String?,
        paused: Boolean,
        showTransport: Boolean,
        indeterminate: Boolean = false
    ) {
        val n = notificationFor(title, progress, targetVideoId, paused, showTransport, indeterminate)
        try {
            if (!foregroundStarted && !degraded) {
                // FOREGROUND_SERVICE_TYPE_DATA_SYNC exists only on API 34+. Passing
                // it on API 29-33 throws IllegalArgumentException -> crash.
                if (Build.VERSION.SDK_INT >= 34) {
                    startForeground(NOTIFICATION_ID, n, android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
                } else {
                    startForeground(NOTIFICATION_ID, n)
                }
                foregroundStarted = true
            } else {
                (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(NOTIFICATION_ID, n)
            }
        } catch (e: Exception) {
            // C-9: surface the degradation instead of swallowing it. The download
            // itself is not aborted — only its protection is gone.
            degraded = true
            notifyDegraded(this, "foreground", e)
            try {
                (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(
                        NOTIFICATION_ID,
                        notificationFor(title, progress, targetVideoId, paused, showTransport, indeterminate)
                    )
            } catch (ne: Exception) {
                Log.w(TAG, "fallback notification notify failed", ne)
            }
        }
    }

    /** Satisfies the startForegroundService contract for a malformed or already-finished start. */
    private fun postPlaceholderAndStop() {
        cancelIdleStop()
        val n = notificationFor(
            getString(R.string.download_notification_downloads),
            0,
            null,
            paused = false,
            showTransport = false
        )
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(NOTIFICATION_ID, n, android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(NOTIFICATION_ID, n)
            }
        } catch (e: Exception) {
            Log.w(TAG, "startForeground failed during cleanup", e)
        }
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (e: Exception) {
            Log.d(TAG, "stopForeground failed during cleanup", e)
        }
        foregroundStarted = false
        if (lastStartId > 0) stopSelf(lastStartId) else stopSelf()
    }

    private fun stopForegroundAndSelf(startId: Int = 0) {
        cancelIdleStop()
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (e: Exception) {
            Log.d(TAG, "stopForeground failed", e)
        }
        if (startId > 0) stopSelf(startId) else stopSelf()
        foregroundStarted = false
        activeDownloads.clear()
        downloadTitles.clear()
        pausedDownloads.clear()
        indeterminateDownloads.clear()
        speedStates.clear()
    }

    private fun transportAction(
        requestCode: Int,
        action: String,
        targetVideoId: String?
    ): PendingIntent {
        val intent = Intent(this, DownloadService::class.java).apply {
            this.action = action
            putExtra(EXTRA_VIDEO_ID, targetVideoId)
            `package` = packageName
        }
        return PendingIntent.getService(this, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun notificationFor(
        title: String,
        progress: Int,
        targetVideoId: String?,
        paused: Boolean,
        showTransport: Boolean,
        indeterminate: Boolean = false
    ): Notification {
        val openIntent = packageManager.getLaunchIntentForPackage(packageName)?.let { base ->
            PendingIntent.getActivity(this, REQUEST_CODE_OPEN, base,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val cancelIntent = Intent(this, DownloadService::class.java).apply {
            action = ACTION_CANCEL
            putExtra(EXTRA_VIDEO_ID, targetVideoId)
            if (activeDownloads.size > 1) putExtra(EXTRA_CANCEL_ALL, true)
            `package` = packageName
        }
        val cancelPending = PendingIntent.getService(this, REQUEST_CODE_CANCEL, cancelIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        val showIndeterminate = !paused && (indeterminate || progress == 0)

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(
                when {
                    paused -> getString(R.string.download_notification_paused, progress)
                    indeterminate -> getString(R.string.download_notification_preparing)
                    progress > 0 -> getString(R.string.download_notification_progress, progress)
                    else -> getString(R.string.download_notification_preparing)
                }
            )
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setProgress(100, if (showIndeterminate) 0 else progress, showIndeterminate)
            .setContentIntent(openIntent)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)

        if (degraded) {
            builder.setSubText(getString(R.string.download_notification_degraded))
        } else if (!paused) {
            // Live transfer rate; hidden once updates go stale so a stopped
            // stream cannot leave a frozen "2.4 MB/s" on screen.
            val speed = targetVideoId?.let { speedStates[it] }
            val age = if (speed != null) android.os.SystemClock.elapsedRealtime() - speed.lastAt else Long.MAX_VALUE
            if (speed != null && age <= 3000L && speed.bytesPerSecond > 0.0) {
                builder.setSubText(formatSpeed(speed.bytesPerSecond))
            }
        }

        if (showTransport && targetVideoId != null) {
            if (paused) {
                builder.addAction(
                    android.R.drawable.ic_media_play,
                    getString(R.string.download_notification_action_resume),
                    transportAction(REQUEST_CODE_RESUME, ACTION_RESUME, targetVideoId)
                )
            } else {
                builder.addAction(
                    android.R.drawable.ic_media_pause,
                    getString(R.string.download_notification_action_pause),
                    transportAction(REQUEST_CODE_PAUSE, ACTION_PAUSE, targetVideoId)
                )
            }
        }

        builder.addAction(
            android.R.drawable.ic_delete,
            getString(R.string.download_notification_action_cancel),
            cancelPending
        )

        return builder.build()
    }

    private fun formatSpeed(bytesPerSecond: Double): String {
        val kb = 1024.0
        val mb = kb * 1024.0
        return when {
            bytesPerSecond >= mb -> String.format(java.util.Locale.US, "%.1f MB/s", bytesPerSecond / mb)
            bytesPerSecond >= kb -> String.format(java.util.Locale.US, "%.0f KB/s", bytesPerSecond / kb)
            else -> String.format(java.util.Locale.US, "%.0f B/s", bytesPerSecond)
        }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (mgr.getNotificationChannel(CHANNEL_ID) == null) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    getString(R.string.download_channel_name),
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = getString(R.string.download_channel_description)
                    setShowBadge(false)
                }
                mgr.createNotificationChannel(ch)
            }
        }
    }

    override fun onDestroy() {
        if (activeInstance === this) {
            activeInstance = null
        }
        super.onDestroy()
        // Flush coalesced chunk offsets before the process may go away.
        runCatching { DownloadChunkStateStore.flushPending(this) }
        cancelIdleStop()
        activeDownloads.clear()
        downloadTitles.clear()
        pausedDownloads.clear()
        speedStates.clear()
        foregroundStarted = false
        // Listeners are lifecycle-managed by YtDownloadPlugin (cleared in plugin cleanup)
        // so that transient service restarts do not drop notification action events.
    }

    override fun onBind(intent: Intent?): IBinder? = null

    /**
     * API 31-33 single-arg timeout callback; delegates to the API 34+ handler
     * with [FOREGROUND_SERVICE_TYPE_DATA_SYNC].
     */
    @Suppress("OVERRIDE_DEPRECATION")
    override fun onTimeout(startId: Int) {
        val fgsType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
        } else {
            1
        }
        onTimeout(startId, fgsType)
    }

    /**
     * B-6: Android 15 (API 35+) applies a cumulative dataSync foreground-time cap
     * and then calls this. An app that does not stop the service inside the grace
     * window is ANR'd or killed, which is how a long download queue used to end on
     * Android 15. Stop the foreground service gracefully, pause the queue and tell
     * the user why, instead of being killed.
     *
     * super.onTimeout is intentionally not relied on: the service is stopped
     * explicitly right here, which is what the platform requires of us.
     */
    override fun onTimeout(startId: Int, fgsType: Int) {
        android.util.Log.w(TAG, "dataSync foreground-time budget exhausted; pausing downloads")
        runCatching { DownloadChunkStateStore.flushPending(this) }
        // Snapshot before stopForegroundAndSelf() wipes instance maps below —
        // listeners and the timeout notice must see consistent state, and the
        // paused mark must survive the stop via timeoutPausedIds (Dart owns it
        // from the callback onward; native keeps a copy for the next instance).
        val snapshotIds = activeDownloads.keys.toList()
        val snapshotTitles = snapshotIds.mapNotNull { id ->
            downloadTitles[id]?.let { id to it }
        }.toMap()
        for (target in snapshotIds) {
            pausedDownloads.add(target)
            timeoutPausedIds.add(target)
            dispatchListener(onDownloadPausedListener, pausedListeners, target)
        }
        degraded = true
        notifyDegraded(this, "timeout", null)
        val title = if (snapshotIds.size > 1) {
            resources.getQuantityString(R.plurals.download_notification_count, snapshotIds.size, snapshotIds.size)
        } else {
            snapshotTitles.values.firstOrNull() ?: getString(R.string.download_notification_downloads)
        }
        // Stop the FGS first so its ongoing notification cannot come back, then
        // leave a dismissible notice (separate id) explaining the pause.
        stopForegroundAndSelf()
        try {
            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .notify(TIMEOUT_NOTIFICATION_ID, timeoutNotification(title))
        } catch (e: Exception) {
            Log.w(TAG, "timeout notification notify failed", e)
        }
    }

    private fun timeoutNotification(title: String): Notification {
        val openIntent = packageManager.getLaunchIntentForPackage(packageName)?.let { base ->
            PendingIntent.getActivity(this, REQUEST_CODE_OPEN, base,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val text = getString(R.string.download_notification_timeout)
        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        if (openIntent != null) builder.setContentIntent(openIntent)
        return builder.build()
    }
}
