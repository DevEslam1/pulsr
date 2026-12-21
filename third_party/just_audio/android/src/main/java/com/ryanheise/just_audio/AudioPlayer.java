package com.ryanheise.just_audio;

import android.content.Context;
import android.media.AudioDeviceCallback;
import android.media.AudioDeviceInfo;
import android.media.AudioManager;
import android.media.audiofx.AudioEffect;
import android.media.audiofx.Equalizer;
import android.media.audiofx.LoudnessEnhancer;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import androidx.media3.common.C;
import androidx.media3.exoplayer.audio.AudioSink;
import androidx.media3.exoplayer.DefaultLivePlaybackSpeedControl;
import androidx.media3.exoplayer.DefaultLoadControl;
import androidx.media3.exoplayer.DefaultRenderersFactory;
import androidx.media3.exoplayer.ExoPlaybackException;
import androidx.media3.exoplayer.LivePlaybackSpeedControl;
import androidx.media3.exoplayer.LoadControl;
import androidx.media3.common.MediaItem;
import androidx.media3.common.PlaybackException;
import androidx.media3.common.PlaybackParameters;
import androidx.media3.common.Player;
import androidx.media3.common.Player.PositionInfo;
import androidx.media3.exoplayer.ExoPlayer;
import androidx.media3.common.Timeline;
import androidx.media3.common.Tracks;
import androidx.media3.common.TrackSelectionParameters;
import androidx.media3.common.TrackSelectionParameters.AudioOffloadPreferences;
import androidx.media3.common.AudioAttributes;
import androidx.media3.exoplayer.NoSampleRenderer;
import androidx.media3.exoplayer.Renderer;
import androidx.media3.exoplayer.RenderersFactory;
import androidx.media3.extractor.DefaultExtractorsFactory;
import androidx.media3.common.Metadata;
import androidx.media3.exoplayer.metadata.MetadataOutput;
import androidx.media3.extractor.metadata.icy.IcyHeaders;
import androidx.media3.extractor.metadata.icy.IcyInfo;
import androidx.media3.exoplayer.source.ClippingMediaSource; // Deprecated
// For some reason, this import triggers the [deprecation] warning, despite the
// warnings being suppressed at each use.
// import androidx.media3.exoplayer.source.ConcatenatingMediaSource; // Deprecated
import androidx.media3.exoplayer.source.MediaSource; // Deprecated
import androidx.media3.exoplayer.source.ProgressiveMediaSource; // Deprecated
import androidx.media3.exoplayer.source.ShuffleOrder;
import androidx.media3.exoplayer.source.ShuffleOrder.DefaultShuffleOrder;
import androidx.media3.exoplayer.source.SilenceMediaSource; // Deprecated
import androidx.media3.common.TrackGroup;
import androidx.media3.exoplayer.dash.DashMediaSource; // Deprecated
import androidx.media3.exoplayer.hls.HlsMediaSource; // Deprecated
import androidx.media3.datasource.DataSource;
import androidx.media3.datasource.DefaultDataSource;
import androidx.media3.datasource.DefaultHttpDataSource;
import androidx.media3.common.MimeTypes;
import androidx.media3.common.util.Util;
import io.flutter.Log;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Iterator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicInteger;

public class AudioPlayer implements MethodCallHandler, Player.Listener, MetadataOutput {
    public static final int ERROR_ABORT = 10000000;

    static final String TAG = "AudioPlayer";

    private static final Executor AAUDIO_PROBE_EXECUTOR =
            Executors.newSingleThreadExecutor(r -> {
                Thread t = new Thread(r, "pulsr-aaudio-probe");
                t.setDaemon(true);
                return t;
            });
    private static volatile Executor probeExecutor = AAUDIO_PROBE_EXECUTOR;
    private static final ConcurrentHashMap<String, Boolean> AAUDIO_PROBE_CACHE =
            new ConcurrentHashMap<>();
    private static final AtomicInteger AAUDIO_PROBE_CACHE_GENERATION =
            new AtomicInteger();

    public static void clearAaudioProbeCache() {
        AAUDIO_PROBE_CACHE_GENERATION.incrementAndGet();
        AAUDIO_PROBE_CACHE.clear();
    }

    static void onRouteChanged() {
        clearAaudioProbeCache();
    }

    static void setProbeExecutorForTest(Executor executor) {
        probeExecutor = executor != null ? executor : AAUDIO_PROBE_EXECUTOR;
    }

    private static Random random = new Random();

    private final Context context;
    private final MethodChannel methodChannel;
    private final BetterEventChannel eventChannel;
    private final BetterEventChannel dataEventChannel;

    private ProcessingState processingState;
    private long updatePosition;
    private long updateTime;
    private long bufferedPosition;
    private Long seekPos;
    private Result prepareResult;
    private Result playResult;
    private Result seekResult;
    private Map<String, MediaSource> mediaSources = new HashMap<String, MediaSource>();
    private final List<MediaSource> loadedSources = new ArrayList<>();
    private ShuffleOrder outputShuffleOrder = new ShuffleOrder.DefaultShuffleOrder(0);
    private IcyInfo icyInfo;
    private IcyHeaders icyHeaders;
    private AudioAttributes pendingAudioAttributes;
    private LoadControl loadControl;
    private boolean offloadSchedulingEnabled;
    private AudioOffloadPreferences audioOffloadPreferences;
    private boolean useLazyPreparation;
    private LivePlaybackSpeedControl livePlaybackSpeedControl;
    private List<Object> rawAudioEffects;
    private List<AudioEffect> audioEffects = new ArrayList<AudioEffect>();
    private Map<String, AudioEffect> audioEffectsMap = new HashMap<String, AudioEffect>();
    private int lastPlaylistLength = 0;
    private Map<String, Object> pendingPlaybackEvent;

    private ExoPlayer player;
    private Integer audioSessionId;
    // Pulsr fork: the active per-sink DSP processor, owned by the swappable
    // sink. Written on the playback thread, read by method-channel calls.
    private volatile NativeDspAudioProcessor dspAudioProcessor;
    // Pulsr fork: opt-in 24/32-bit float output path. Off by default so the
    // audio sink is built exactly as before (16-bit) unless Dart enables it.
    private volatile boolean floatOutputEnabled = true;
    // Pulsr fork: opt-in AAudio "Direct" output path. Off by default so the
    // sink is built exactly as before (DefaultAudioSink + DSP chain). When
    // enabled, the inner Media3 sink is AAudioAudioSink (bit-perfect; the DSP
    // processor chain is bypassed in this mode).
    private volatile boolean aaudioOutputEnabled = false;
    private volatile boolean aaudioPreferExclusive = true;
    private volatile int aaudioTargetBufferMs = 120;
    // Pulsr fork: true low-power route. Skips NativeDspAudioProcessor instantiation
    // completely for eligible integer PCM, routing straight to DefaultAudioSink.
    private volatile boolean lowPowerRouteEnabled = false;
    private volatile boolean disposed = false;
    private int aaudioRequestGeneration = 0;
    // Pulsr fork: the enable probe repeats on every request (toggle, buffer or
    // route change), so a requested-vs-proven encoding mismatch is logged once
    // per player instead of once per attempt.
    private volatile boolean aaudioProbeEncodingMismatchLogged = false;
    private AudioDeviceCallback routeDeviceCallback;
    private boolean routeCallbackPrimed = false;
    // Pulsr fork: tap-side SRC target (device output rate). 0 = disabled: the
    // AudioTrack opens at the source rate as before and AudioFlinger performs
    // any rate conversion. When set, the DSP processor declares this rate as
    // its output and converts ahead of the DSP chain with the native 64-tap
    // polyphase resampler.
    private volatile int tapSrcTargetRate = 0;
    private volatile boolean tapSrcFailed = false;
    // Pulsr fork: stable sink that swaps its inner backend on output-mode
    // changes instead of releasing/re-preparing the whole ExoPlayer.
    private volatile OutputSinkControl sinkWrapper;
    private Integer errorCode;
    private String errorMessage;
    private Integer currentIndex;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable bufferWatcher = new Runnable() {
        @Override
        public void run() {
            if (player == null) {
                return;
            }

            long newBufferedPosition = player.getBufferedPosition();
            if (newBufferedPosition != bufferedPosition) {
                // This method updates bufferedPosition.
                broadcastImmediatePlaybackEvent();
            }
            switch (player.getPlaybackState()) {
            case Player.STATE_BUFFERING:
                handler.postDelayed(this, 200);
                break;
            case Player.STATE_READY:
                if (player.getPlayWhenReady()) {
                    handler.postDelayed(this, 500);
                } else {
                    handler.postDelayed(this, 1000);
                }
                break;
            default:
                // Stop watching buffer
            }
        }
    };

    public AudioPlayer(
        final Context applicationContext,
        final BinaryMessenger messenger,
        final String id,
        Map<?, ?> audioLoadConfiguration,
        List<Object> rawAudioEffects,
        Map<?, ?> audioOffloadPreferences,
        Boolean offloadSchedulingEnabled,
        Boolean useLazyPreparation
    ) {
        this.context = applicationContext;
        this.rawAudioEffects = rawAudioEffects;
        this.offloadSchedulingEnabled = offloadSchedulingEnabled != null ? offloadSchedulingEnabled : false;
        this.useLazyPreparation = useLazyPreparation != null ? useLazyPreparation : false;

        if (audioOffloadPreferences != null) {
            this.audioOffloadPreferences = new AudioOffloadPreferences.Builder()
                .setIsGaplessSupportRequired((Boolean)audioOffloadPreferences.get("isGaplessSupportRequired"))
                .setIsSpeedChangeSupportRequired((Boolean)audioOffloadPreferences.get("isSpeedChangeSupportRequired"))
                .setAudioOffloadMode((Integer)audioOffloadPreferences.get("audioOffloadMode"))
                .build();
        } else {
            final int offloadMode = this.offloadSchedulingEnabled
                ? AudioOffloadPreferences.AUDIO_OFFLOAD_MODE_ENABLED
                : AudioOffloadPreferences.AUDIO_OFFLOAD_MODE_DISABLED;
            this.audioOffloadPreferences = new AudioOffloadPreferences.Builder()
                .setIsGaplessSupportRequired(!this.offloadSchedulingEnabled)
                .setIsSpeedChangeSupportRequired(!this.offloadSchedulingEnabled)
                .setAudioOffloadMode(offloadMode)
                .build();
        }

        methodChannel = new MethodChannel(messenger, "com.ryanheise.just_audio.methods." + id);
        methodChannel.setMethodCallHandler(this);
        eventChannel = new BetterEventChannel(messenger, "com.ryanheise.just_audio.events." + id);
        dataEventChannel = new BetterEventChannel(messenger, "com.ryanheise.just_audio.data." + id);
        processingState = ProcessingState.idle;
        if (audioLoadConfiguration != null) {
            Map<?, ?> loadControlMap = (Map<?, ?>)audioLoadConfiguration.get("androidLoadControl");
            if (loadControlMap != null) {
                DefaultLoadControl.Builder builder = new DefaultLoadControl.Builder()
                    .setBufferDurationsMs(
                        (int)((getLong(loadControlMap.get("minBufferDuration")))/1000),
                        (int)((getLong(loadControlMap.get("maxBufferDuration")))/1000),
                        (int)((getLong(loadControlMap.get("bufferForPlaybackDuration")))/1000),
                        (int)((getLong(loadControlMap.get("bufferForPlaybackAfterRebufferDuration")))/1000)
                    )
                    .setPrioritizeTimeOverSizeThresholds((Boolean)loadControlMap.get("prioritizeTimeOverSizeThresholds"))
                    .setBackBuffer((int)((getLong(loadControlMap.get("backBufferDuration")))/1000), false);
                if (loadControlMap.get("targetBufferBytes") != null) {
                    builder.setTargetBufferBytes((Integer)loadControlMap.get("targetBufferBytes"));
                }
                loadControl = builder.build();
            }
            Map<?, ?> livePlaybackSpeedControlMap = (Map<?, ?>)audioLoadConfiguration.get("androidLivePlaybackSpeedControl");
            if (livePlaybackSpeedControlMap != null) {
                DefaultLivePlaybackSpeedControl.Builder builder = new DefaultLivePlaybackSpeedControl.Builder()
                    .setFallbackMinPlaybackSpeed((float)((double)((Double)livePlaybackSpeedControlMap.get("fallbackMinPlaybackSpeed"))))
                    .setFallbackMaxPlaybackSpeed((float)((double)((Double)livePlaybackSpeedControlMap.get("fallbackMaxPlaybackSpeed"))))
                    .setMinUpdateIntervalMs(((getLong(livePlaybackSpeedControlMap.get("minUpdateInterval")))/1000))
                    .setProportionalControlFactor((float)((double)((Double)livePlaybackSpeedControlMap.get("proportionalControlFactor"))))
                    .setMaxLiveOffsetErrorMsForUnitSpeed(((getLong(livePlaybackSpeedControlMap.get("maxLiveOffsetErrorForUnitSpeed")))/1000))
                    .setTargetLiveOffsetIncrementOnRebufferMs(((getLong(livePlaybackSpeedControlMap.get("targetLiveOffsetIncrementOnRebuffer")))/1000))
                    .setMinPossibleLiveOffsetSmoothingFactor((float)((double)((Double)livePlaybackSpeedControlMap.get("minPossibleLiveOffsetSmoothingFactor"))));
                livePlaybackSpeedControl = builder.build();
            }
        }
    }

    private void startWatchingBuffer() {
        handler.removeCallbacks(bufferWatcher);
        handler.post(bufferWatcher);
    }

    private void setAudioSessionId(int audioSessionId) {
        if (audioSessionId == C.AUDIO_SESSION_ID_UNSET) {
            this.audioSessionId = null;
        } else {
            this.audioSessionId = audioSessionId;
        }
        clearAudioEffects();
        if (this.audioSessionId != null && rawAudioEffects != null) {
            for (Object rawAudioEffect : rawAudioEffects) {
                Map<?, ?> json = (Map<?, ?>)rawAudioEffect;
                AudioEffect audioEffect = decodeAudioEffect(rawAudioEffect, this.audioSessionId);
                if ((Boolean)json.get("enabled")) {
                    audioEffect.setEnabled(true);
                }
                audioEffects.add(audioEffect);
                audioEffectsMap.put((String)json.get("type"), audioEffect);
            }
        }
        enqueuePlaybackEvent();
        registerRouteChangeCallback();
    }

    private void registerRouteChangeCallback() {
        if (disposed) return;
        unregisterRouteChangeCallback();
        try {
            final AudioManager audioManager =
                    (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
            if (audioManager == null) return;
            routeCallbackPrimed = false;
            routeDeviceCallback = new AudioDeviceCallback() {
                @Override
                public void onAudioDevicesAdded(AudioDeviceInfo[] addedDevices) {
                    if (!routeCallbackPrimed) {
                        routeCallbackPrimed = true;
                        return;
                    }
                    onRouteChanged();
                }

                @Override
                public void onAudioDevicesRemoved(AudioDeviceInfo[] removedDevices) {
                    routeCallbackPrimed = true;
                    onRouteChanged();
                }
            };
            audioManager.registerAudioDeviceCallback(routeDeviceCallback, handler);
        } catch (RuntimeException ignored) {
        }
    }

    private void unregisterRouteChangeCallback() {
        final AudioDeviceCallback cb = routeDeviceCallback;
        routeDeviceCallback = null;
        if (cb == null) return;
        try {
            final AudioManager audioManager =
                    (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
            if (audioManager != null) {
                audioManager.unregisterAudioDeviceCallback(cb);
            }
        } catch (RuntimeException ignored) {
        }
    }

    @Override
    public void onAudioSessionIdChanged(int audioSessionId) {
        setAudioSessionId(audioSessionId);
        broadcastPendingPlaybackEvent();
    }

    @Override
    public void onMetadata(Metadata metadata) {
        for (int i = 0; i < metadata.length(); i++) {
            final Metadata.Entry entry = metadata.get(i);
            if (entry instanceof IcyInfo) {
                icyInfo = (IcyInfo) entry;
                broadcastImmediatePlaybackEvent();
            }
        }
    }

    @Override
    public void onTracksChanged(Tracks tracks) {
        androidx.media3.common.Format detectedAudioFormat = null;
        for (int i = 0; i < tracks.getGroups().size(); i++) {
            Tracks.Group group = tracks.getGroups().get(i);
            TrackGroup trackGroup = group.getMediaTrackGroup();
            boolean isSelectedAudio = group.getType() == C.TRACK_TYPE_AUDIO && group.isSelected();

            for (int j = 0; j < trackGroup.length; j++) {
                androidx.media3.common.Format fmt = trackGroup.getFormat(j);
                if (isSelectedAudio && group.isTrackSelected(j)) {
                    detectedAudioFormat = fmt;
                }
                Metadata metadata = fmt.metadata;

                if (metadata != null) {
                    for (int k = 0; k < metadata.length(); k++) {
                        final Metadata.Entry entry = metadata.get(k);
                        if (entry instanceof IcyHeaders) {
                            icyHeaders = (IcyHeaders) entry;
                            broadcastImmediatePlaybackEvent();
                        }
                    }
                }
            }
        }
        if (detectedAudioFormat == null && player != null) {
            detectedAudioFormat = player.getAudioFormat();
        }
        if (detectedAudioFormat != null
                && (detectedAudioFormat.sampleRate > 0
                        || detectedAudioFormat.channelCount > 0
                        || detectedAudioFormat.pcmEncoding != C.ENCODING_INVALID)) {
            final androidx.media3.common.Format reported = detectedAudioFormat;
            handler.post(() -> {
                if (disposed) return;
                try {
                    methodChannel.invokeMethod("dspTrackFormat", mapOf(
                            "sampleRate", reported.sampleRate,
                            "channelCount", reported.channelCount,
                            "pcmEncoding", reported.pcmEncoding));
                } catch (RuntimeException ignored) {
                }
            });
        }
    }

    private boolean updatePositionIfChanged() {
        if (player == null) return false;
        if (!player.getPlayWhenReady() || processingState != ProcessingState.ready) {
            if (getCurrentPosition() == updatePosition) return false;
        }
        updatePosition = getCurrentPosition();
        updateTime = System.currentTimeMillis();
        return true;
    }

    private void updatePosition() {
        updatePosition = getCurrentPosition();
        updateTime = System.currentTimeMillis();
    }

    @Override
    public void onPositionDiscontinuity(PositionInfo oldPosition, PositionInfo newPosition, int reason) {
        updatePosition();
        switch (reason) {
        case Player.DISCONTINUITY_REASON_AUTO_TRANSITION:
        case Player.DISCONTINUITY_REASON_SEEK:
            updateCurrentIndex();
            break;
        }
        broadcastImmediatePlaybackEvent();
    }

    @Override
    public void onTimelineChanged(Timeline timeline, int reason) {
        if (processingState == ProcessingState.loading) {
            return;
        }
        if (updateCurrentIndex()) {
            broadcastImmediatePlaybackEvent();
        }
        if (player.getPlaybackState() == Player.STATE_ENDED) {
            try {
                if (player.getPlayWhenReady()) {
                    if (lastPlaylistLength == 0 && player.getMediaItemCount() > 0) {
                        player.seekTo(0, 0L);
                    } else if (player.hasNextMediaItem()) {
                        player.seekToNextMediaItem();
                    }
                } else {
                    if (player.getCurrentMediaItemIndex() < player.getMediaItemCount()) {
                        player.seekTo(player.getCurrentMediaItemIndex(), 0L);
                    }
                }
            } catch (Exception e) {
                e.printStackTrace();
            }
        }
        lastPlaylistLength = player.getMediaItemCount();
    }

    private boolean updateCurrentIndex() {
        if (processingState == ProcessingState.loading) {
            return false;
        }
        Integer newIndex = player.getCurrentMediaItemIndex();
        // newIndex is never null.
        // currentIndex is sometimes null.
        if (!newIndex.equals(currentIndex)) {
            currentIndex = newIndex;
            return true;
        }
        return false;
    }

    @Override
    public void onPlaybackStateChanged(int playbackState) {
        switch (playbackState) {
        case Player.STATE_READY:
            if (player.getPlayWhenReady())
                updatePosition();
            processingState = ProcessingState.ready;
            errorCode = null;
            errorMessage = null;
            broadcastImmediatePlaybackEvent();
            if (prepareResult != null) {
                Map<String, Object> response = new HashMap<>();
                response.put("duration", getDuration() == C.TIME_UNSET ? null : (1000 * getDuration()));
                prepareResult.success(response);
                prepareResult = null;
                if (pendingAudioAttributes != null) {
                    player.setAudioAttributes(pendingAudioAttributes, false);
                    pendingAudioAttributes = null;
                }
            }
            if (seekResult != null) {
                completeSeek();
            }
            break;
        case Player.STATE_BUFFERING:
            updatePositionIfChanged();
            if (processingState != ProcessingState.buffering && processingState != ProcessingState.loading) {
                processingState = ProcessingState.buffering;
                errorCode = null;
                errorMessage = null;
                broadcastImmediatePlaybackEvent();
            }
            startWatchingBuffer();
            break;
        case Player.STATE_ENDED:
            if (processingState != ProcessingState.completed) {
                updatePosition();
                processingState = ProcessingState.completed;
                errorCode = null;
                errorMessage = null;
                broadcastImmediatePlaybackEvent();
            }
            if (prepareResult != null) {
                Map<String, Object> response = new HashMap<>();
                response.put("duration", getDuration() == C.TIME_UNSET ? null : (1000 * getDuration()));
                prepareResult.success(response);
                prepareResult = null;
                if (pendingAudioAttributes != null) {
                    player.setAudioAttributes(pendingAudioAttributes, false);
                    pendingAudioAttributes = null;
                }
            }
            if (playResult != null) {
                playResult.success(new HashMap<String, Object>());
                playResult = null;
            }
            break;
        }
    }

    @Override
    public void onPlayerError(PlaybackException error) {
        if (aaudioOutputEnabled && error instanceof ExoPlaybackException
                && ((ExoPlaybackException) error).type == ExoPlaybackException.TYPE_RENDERER) {
            Throwable cause = ((ExoPlaybackException) error).getRendererException();
            while (cause != null) {
                if (cause instanceof AudioSink.ConfigurationException
                        || cause instanceof AudioSink.InitializationException
                        || cause instanceof AudioSink.WriteException) {
                    // A stream can be refused after the setting was accepted
                    // (a new song or device). Swap the inner sink in place and
                    // retry; never rebuild the player or label this as exclusive.
                    // The probe certified this tuple, so clear its verdict the
                    // way onAaudioOutputRejected does: re-enabling must re-probe
                    // instead of reusing a success that just failed on device.
                    clearAaudioProbeCache();
                    Log.w(TAG, "AAudio output refused; restoring AudioTrack", error);
                    final boolean wasAaudioEnabled = aaudioOutputEnabled;
                    aaudioOutputEnabled = false;
                    if (wasAaudioEnabled) {
                        notifyOutputModeToDart("aaudio_rejected", false, floatOutputEnabled);
                    }
                    Runnable doFallback = () -> {
                        if (player == null) return;
                        if (sinkWrapper != null) sinkWrapper.requestModeChange(true);
                        // A renderer error parks the player in IDLE; retry with
                        // the replacement sink. The mode-change message itself is
                        // applied by the following configure if this lands first.
                        if (!loadedSources.isEmpty()
                                && player.getPlaybackState() == Player.STATE_IDLE) {
                            player.prepare();
                        }
                    };
                    if (android.os.Looper.myLooper() == handler.getLooper()) {
                        doFallback.run();
                    } else {
                        handler.post(doFallback);
                    }
                    return;
                }
                cause = cause.getCause();
            }
        }
        if (error instanceof ExoPlaybackException) {
            final ExoPlaybackException exoError = (ExoPlaybackException)error;
            String errorMessage = exoError.getMessage();
            switch (exoError.type) {
            case ExoPlaybackException.TYPE_SOURCE:
                // ExoPlayer's own message is the literal "Source error"; the
                // actionable verdict (HTTP 403, DNS failure, timeout) lives on
                // the source cause. Forward it so the Dart classifier can pick
                // the right remedy instead of seeing an opaque string.
                final Throwable sourceError = exoError.getSourceException();
                final String causeMessage = sourceError.getMessage();
                errorMessage = "Source error: " + (causeMessage == null || causeMessage.isEmpty()
                        ? sourceError.getClass().getSimpleName()
                        : causeMessage);
                Log.e(TAG, "TYPE_SOURCE: " + errorMessage, sourceError);
                break;

            case ExoPlaybackException.TYPE_RENDERER:
                Log.e(TAG, "TYPE_RENDERER: " + exoError.getRendererException().getMessage());
                break;

            case ExoPlaybackException.TYPE_UNEXPECTED:
                Log.e(TAG, "TYPE_UNEXPECTED: " + exoError.getUnexpectedException().getMessage());
                break;

            default:
                Log.e(TAG, "default ExoPlaybackException: " + exoError.getUnexpectedException().getMessage());
            }
            // TODO: send both errorCode and type
            sendError(exoError.type, errorMessage, mapOf("index", currentIndex));
        } else {
            Log.e(TAG, "default PlaybackException: " + error.getMessage());
            sendError(error.errorCode, error.getMessage(), mapOf("index", currentIndex));
        }
    }

    /** AAudio availability seam, overridable in JVM tests. */
    boolean isAaudioOutputSupported() {
        return Build.VERSION.SDK_INT >= 28 && AaudioNativeBridge.ensureAvailable();
    }

    /**
     * Probes one real AAudio stream before AAudio Direct is accepted. Kept
     * package-private/overridable so JVM tests can exercise the mode-change
     * path without native code.
     */
    long openAaudioProbeStream(int sampleRate, int channels, int nativeEncoding,
            int targetBufferMs, boolean preferExclusive, int deviceId) {
        return AaudioNativeBridge.nativeOpenForDevice(sampleRate, channels,
                nativeEncoding, preferExclusive, targetBufferMs, deviceId);
    }

    /**
     * Probes one real AAudio stream and reports the encoding the device
     * actually opened: the {@code AaudioNativeBridge.ENCODING_PCM_*} value on
     * success, 0 when the device granted no stream for this encoding (or only
     * a shared one while exclusive was requested), and -1 when the probe was
     * refused outright (missing native library or runtime failure) so the
     * remaining candidates are pointless.
     */
    int probeAaudioEncoding(int sampleRate, int channels, int nativeEncoding,
            int targetBufferMs, boolean preferExclusive) {
        long probe = 0L;
        try {
            final int deviceId = PulsrOutputRouting.preferredDeviceId();
            probe = openAaudioProbeStream(sampleRate, channels,
                    nativeEncoding, targetBufferMs, preferExclusive, deviceId);
            if (probe == 0L) return 0;
            // If exclusive mode was requested, confirm the stream really is
            // exclusive; a device may silently grant shared mode instead.
            if (preferExclusive && !AaudioNativeBridge.nativeIsExclusive(probe)) {
                Log.w(TAG, "AAudio probe opened in shared mode (encoding=" + nativeEncoding
                        + "); exclusive not available");
                return 0;
            }
            return nativeEncoding;
        } catch (LinkageError | RuntimeException refused) {
            Log.w(TAG, "AAudio output probe refused", refused);
            return -1;
        } finally {
            if (probe != 0L) AaudioNativeBridge.nativeClose(probe);
        }
    }

    /**
     * Per-candidate seam over {@link #probeAaudioEncoding}, kept
     * package-private/overridable so JVM tests can drive the candidate loop
     * without native code. Returns the encoding that opened, 0 when nothing
     * opened, -1 when refused.
     */
    int probeSingleAaudioEncoding(int sampleRate, int channels, int nativeEncoding,
            int targetBufferMs, boolean preferExclusive) {
        return probeAaudioEncoding(sampleRate, channels, nativeEncoding,
                targetBufferMs, preferExclusive);
    }

    /**
     * Logs the requested-vs-proven encoding mismatch once per player: the
     * enabling request repeats (toggle, buffer or route change) and one line
     * is enough to explain why AAudio Direct stays off.
     */
    private void logAaudioProbeEncodingMismatch(int requested, int proved) {
        if (aaudioProbeEncodingMismatchLogged) return;
        aaudioProbeEncodingMismatchLogged = true;
        Log.w(TAG, "AAudio probe opened encoding " + proved
                + " but the sink will open encoding " + requested
                + "; refusing AAudio Direct");
    }

    private static int toAaudioProbeEncoding(int pcmEncoding) {
        if (pcmEncoding == C.ENCODING_PCM_24BIT) {
            return AaudioNativeBridge.ENCODING_PCM_I24_PACKED;
        }
        if (pcmEncoding == C.ENCODING_PCM_32BIT) {
            return Build.VERSION.SDK_INT >= 31
                    ? AaudioNativeBridge.ENCODING_PCM_I32
                    : AaudioNativeBridge.ENCODING_PCM_FLOAT;
        }
        if (pcmEncoding == C.ENCODING_PCM_FLOAT) {
            return AaudioNativeBridge.ENCODING_PCM_FLOAT;
        }
        return AaudioNativeBridge.ENCODING_PCM_I16;
    }

    boolean probeAaudioOutput(int sampleRate, int channels, int targetBufferMs,
            boolean preferExclusive) {
        return probeAaudioOutput(sampleRate, channels, targetBufferMs, preferExclusive,
                C.ENCODING_PCM_16BIT);
    }

    boolean probeAaudioOutput(int sampleRate, int channels, int targetBufferMs,
            boolean preferExclusive, int pcmEncoding) {
        final int primary = toAaudioProbeEncoding(pcmEncoding);
        final int[] candidates = Build.VERSION.SDK_INT >= 31
                ? new int[] {
                    primary,
                    AaudioNativeBridge.ENCODING_PCM_I16,
                    AaudioNativeBridge.ENCODING_PCM_I24_PACKED,
                    AaudioNativeBridge.ENCODING_PCM_I32,
                }
                : (preferExclusive
                        ? new int[] {
                            primary == AaudioNativeBridge.ENCODING_PCM_FLOAT
                                    ? AaudioNativeBridge.ENCODING_PCM_I24_PACKED : primary,
                            AaudioNativeBridge.ENCODING_PCM_I16,
                            AaudioNativeBridge.ENCODING_PCM_I24_PACKED,
                        }
                        : new int[] {
                            primary,
                            AaudioNativeBridge.ENCODING_PCM_I16,
                            AaudioNativeBridge.ENCODING_PCM_I24_PACKED,
                            AaudioNativeBridge.ENCODING_PCM_FLOAT,
                        });
        final LinkedHashSet<Integer> uniqueCandidates = new LinkedHashSet<>();
        for (int enc : candidates) {
            uniqueCandidates.add(enc);
        }
        for (int enc : uniqueCandidates) {
            final int proved = probeSingleAaudioEncoding(
                    sampleRate, channels, enc, targetBufferMs, preferExclusive);
            // -1 is a hard refusal: no candidate will open, stop probing.
            if (proved < 0) return false;
            if (proved > 0) {
                // The sink opens the REQUESTED encoding later
                // (AAudioAudioSink.configure), so a fallback encoding that
                // opens proves nothing about the request. Certifying it would
                // swap the sink onto a stream the device refuses and drop the
                // audio mid-play; leave AAudio Direct off instead.
                if (proved != primary) {
                    logAaudioProbeEncodingMismatch(primary, proved);
                }
                return proved == primary;
            }
        }
        return false;
    }

    private void finishAaudioProbe(int requestGeneration, boolean enabled,
            boolean changed, boolean probeOk, Result result) {
        if (disposed || requestGeneration != aaudioRequestGeneration) {
            result.success(false);
            return;
        }
        // probeOk is true only when the probe proved the REQUESTED encoding
        // (see probeAaudioOutput). A device that opened only a fallback
        // encoding therefore lands here as false, so AAudio Direct stays off
        // and the Dart layer refuses the mode instead of swapping the sink
        // onto a stream that would fail mid-play.
        final boolean modeChanged = aaudioOutputEnabled != probeOk;
        final boolean forceReconfigure = probeOk && changed && !modeChanged;
        aaudioOutputEnabled = probeOk;
        if (sinkWrapper != null && (modeChanged || forceReconfigure)) {
            // Apply on the playback thread by swapping the inner sink; the
            // ExoPlayer (and any in-flight load/seek) is left untouched.
            sinkWrapper.requestModeChange(forceReconfigure);
        }
        result.success(probeOk == enabled);
    }

    private void completeSeek() {
        seekPos = null;
        seekResult.success(new HashMap<String, Object>());
        seekResult = null;
    }

    @Override
    public void onMethodCall(final MethodCall call, final Result result) {
        try {
            // Pulsr fork: the float-output preference must reach the player BEFORE
            // the sink is built, so handle it without forcing initialization. Once
            // the player exists the flag is stored and the stable sink wrapper
            // swaps its inner backend on the playback thread (no player teardown).
            if ("dspSetFloatOutput".equals(call.method)) {
                Boolean requested = call.argument("enabled");
                boolean enabled = requested != null && requested;
                result.success(applyFloatOutput(enabled));
                return;
            }

            // Pulsr fork: true low-power route preference.
            if ("dspSetLowPowerRoute".equals(call.method)) {
                Boolean requested = call.argument("enabled");
                boolean enabled = requested != null && requested;
                result.success(applyLowPowerRoute(enabled));
                return;
            }

            if ("dspIsLowPowerBypassed".equals(call.method)) {
                if (sinkWrapper instanceof PulsrAudioSink) {
                    result.success(((PulsrAudioSink) sinkWrapper).isLowPowerBypassActiveForTelemetry());
                } else {
                    result.success(false);
                }
                return;
            }

            // Pulsr fork: tap-side SRC target rate (device output rate). Handled
            // before initialization like dspSetFloatOutput; 0 disables. Takes
            // effect on the processor's next configure (rate changes mid-stream
            // require a sink reconfigure, which the caller triggers via a route
            // change or mode swap).
            if ("dspSetTapSrcRate".equals(call.method)) {
                Integer rate = call.argument("rate");
                int r = rate == null ? 0 : rate;
                int normalized = (r >= 8000 && r <= 768000) ? r : 0;
                final boolean rateChanged = normalized != tapSrcTargetRate;
                // Same-rate re-sends deliberately keep the failure latch (avoids
                // retry loops); only a different rate clears it.
                if (rateChanged) {
                    tapSrcFailed = false;
                    if (sinkWrapper != null) sinkWrapper.clearTapSrcFailed();
                }
                tapSrcTargetRate = normalized;
                if (dspAudioProcessor != null) {
                    dspAudioProcessor.setTapSrcTargetRate(tapSrcFailed ? 0 : tapSrcTargetRate);
                    // The output format is latched in onConfigure, so a live
                    // rate change needs a forced sink reconfigure.
                    if (rateChanged && sinkWrapper != null) {
                        sinkWrapper.requestModeChange(true);
                    }
                }
                result.success(true);
                return;
            }

            // Pulsr fork: rebuild the inner sink with the current policies.
            // The integer Bit-Perfect bypass is latched by configure(), so a
            // bypass change made mid-track otherwise waits for the next track
            // and the platform keeps reporting the mixer as inactive. Callers
            // pause first, so the delegate rebuild is inaudible; with no format
            // loaded this is a no-op.
            if ("dspReconfigureSink".equals(call.method)) {
                if (sinkWrapper == null) {
                    result.success(false);
                    return;
                }
                // Run the forced rebuild asynchronously on ExoPlayer's playback
                // thread and reply on the main handler once done, avoiding any
                // main-thread CountDownLatch stall while still guaranteeing the
                // swap finishes before the Dart caller invokes play().
                final java.util.concurrent.atomic.AtomicBoolean replied =
                        new java.util.concurrent.atomic.AtomicBoolean(false);
                final Runnable timeout = () -> {
                    if (replied.compareAndSet(false, true)) {
                        try { result.success(false); } catch (RuntimeException ignored) {}
                    }
                };
                handler.postDelayed(timeout, 600);
                sinkWrapper.reconfigureAsync(applied -> handler.post(() -> {
                    handler.removeCallbacks(timeout);
                    if (replied.compareAndSet(false, true)) {
                        try { result.success(Boolean.TRUE.equals(applied)); }
                        catch (RuntimeException ignored) {}
                    }
                }));
                return;
            }

            // Pulsr fork: AAudio Direct output preference must reach the player
            // BEFORE the sink is built, so handle it without forcing
            // initialization (same pattern as dspSetFloatOutput).
            if ("dspSetAaudioOutput".equals(call.method)) {
                final int requestGeneration = ++aaudioRequestGeneration;
                Boolean requested = call.argument("enabled");
                Boolean exclusive = call.argument("preferExclusive");
                Integer bufferMs = call.argument("targetBufferMs");
                boolean enabled = requested != null && requested;
                boolean changed = false;
                if (exclusive != null) {
                    changed |= aaudioPreferExclusive != exclusive;
                    aaudioPreferExclusive = exclusive;
                }
                if (bufferMs != null) {
                    // 8 ms is the low-latency wired/USB target documented by the
                    // caller-side controller; anything outside 8..1000 is a bad
                    // request and keeps the previous value instead of silently
                    // pretending it was applied.
                    if (bufferMs >= 8 && bufferMs <= 1000) {
                        changed |= aaudioTargetBufferMs != bufferMs;
                        aaudioTargetBufferMs = bufferMs;
                    } else {
                        Log.w(TAG, "Ignoring AAudio targetBufferMs=" + bufferMs
                                + " outside 8..1000");
                    }
                }
                boolean effective = enabled && isAaudioOutputSupported();
                if (effective && (!aaudioOutputEnabled || changed)) {
                    // Library availability alone says nothing about whether this
                    // device grants the requested sharing mode. Probe a real stream
                    // on a dedicated single-thread executor before accepting.
                    androidx.media3.common.Format format = player == null ? null : player.getAudioFormat();
                    Integer requestedRate = call.argument("sampleRate");
                    int rate = (requestedRate != null && requestedRate > 0)
                            ? requestedRate
                            : (format != null && format.sampleRate > 0 ? format.sampleRate : 48000);
                    Integer requestedChannels = call.argument("channelCount");
                    int channels = (requestedChannels != null && requestedChannels > 0)
                            ? requestedChannels
                            : (format != null && format.channelCount > 0 ? format.channelCount : 2);
                    Integer requestedEncoding = call.argument("pcmEncoding");
                    int pcmEncoding = (requestedEncoding != null
                            && requestedEncoding != androidx.media3.common.C.ENCODING_INVALID)
                            ? requestedEncoding
                            : (format != null ? format.pcmEncoding
                                    : androidx.media3.common.C.ENCODING_INVALID);
                    final int probeEncoding = (pcmEncoding == androidx.media3.common.C.ENCODING_INVALID)
                            ? androidx.media3.common.C.ENCODING_PCM_16BIT
                            : pcmEncoding;
                    final int deviceId = PulsrOutputRouting.preferredDeviceId();
                    final boolean preferExclusiveSnapshot = aaudioPreferExclusive;
                    final int targetBufferSnapshot = aaudioTargetBufferMs;
                    final String cacheKey = deviceId + ":" + rate + ":" + channels + ":"
                            + probeEncoding + ":" + preferExclusiveSnapshot
                            + ":" + targetBufferSnapshot;
                    final Boolean cached = AAUDIO_PROBE_CACHE.get(cacheKey);
                    if (cached != null) {
                        finishAaudioProbe(requestGeneration, enabled, changed, cached, result);
                        return;
                    }
                    final int cacheGeneration = AAUDIO_PROBE_CACHE_GENERATION.get();
                    final boolean changedSnapshot = changed;
                    probeExecutor.execute(() -> {
                        final boolean probeOk = (probeEncoding == androidx.media3.common.C.ENCODING_PCM_16BIT)
                                ? probeAaudioOutput(rate, channels,
                                        targetBufferSnapshot, preferExclusiveSnapshot)
                                : probeAaudioOutput(rate, channels,
                                        targetBufferSnapshot, preferExclusiveSnapshot, probeEncoding);
                        if (AAUDIO_PROBE_CACHE_GENERATION.get() == cacheGeneration
                                && PulsrOutputRouting.preferredDeviceId() == deviceId) {
                            AAUDIO_PROBE_CACHE.put(cacheKey, probeOk);
                        }
                        handler.post(() -> finishAaudioProbe(
                                requestGeneration, enabled, changedSnapshot, probeOk, result));
                    });
                    return;
                }
                finishAaudioProbe(requestGeneration, enabled, changed, effective, result);
                return;
            }
        } catch (RuntimeException e) {
            result.error("dsp_error", e.getMessage(), null);
            return;
        }

        ensurePlayerInitialized();

        try {
            switch (call.method) {
            case "load":
                Long initialPosition = getLong(call.argument("initialPosition"));
                Integer initialIndex = call.argument("initialIndex");
                Map<?, ?> audioSourceMap = call.argument("audioSource");
                MediaSource[] children = getAudioSourcesArray(audioSourceMap.get("children"));
                ShuffleOrder shuffleOrder = decodeShuffleOrder(mapGet(audioSourceMap, "shuffleOrder"));
                load(Arrays.asList(children), shuffleOrder,
                        initialPosition == null ? C.TIME_UNSET : initialPosition / 1000,
                        initialIndex, result);
                break;
            case "play":
                play(result);
                break;
            case "pause":
                pause();
                result.success(new HashMap<String, Object>());
                break;
            case "setVolume":
                setVolume((float) ((double) ((Double) call.argument("volume"))));
                result.success(new HashMap<String, Object>());
                break;
            case "dspSetGainCurve": {
                // Pulsr fork: arm a sample-accurate piecewise-linear gain ramp
                // on this player's NativeDspAudioProcessor. Responds false when
                // unsupported so Dart falls back to stepped setVolume().
                boolean applied = false;
                try {
                    // AAudio Direct replaces the whole sink and bypasses the
                    // processor chain, so the curve would never be applied.
                    // Report unsupported so callers fall back to stepped
                    // volume instead of silently not fading at all.
                    if (aaudioOutputEnabled) {
                        result.success(false);
                        break;
                    }
                    List<?> gains = call.argument("gains");
                    Integer segmentMs = call.argument("segmentMs");
                    if (dspAudioProcessor != null && gains != null && !gains.isEmpty()) {
                        double[] curve = new double[gains.size()];
                        boolean valid = true;
                        for (int i = 0; i < curve.length; i++) {
                            Object g = gains.get(i);
                            if (!(g instanceof Number)) {
                                valid = false;
                                break;
                            }
                            curve[i] = ((Number) g).doubleValue();
                        }
                        if (valid) {
                            applied = dspAudioProcessor.setGainCurve(curve,
                                    segmentMs == null ? 20 : segmentMs);
                        }
                    }
                } catch (Exception e) {
                    Log.w(TAG, "dspSetGainCurve failed: " + e.getMessage());
                    applied = false;
                }
                result.success(applied);
                break;
            }
            case "dspClearGainCurve":
                result.success(dspAudioProcessor != null && dspAudioProcessor.clearGainCurve());
                break;
            case "dspSetTransitionMuted":
                result.success(!aaudioOutputEnabled && dspAudioProcessor != null &&
                        dspAudioProcessor.setTransitionMuted(Boolean.TRUE.equals(call.argument("muted"))));
                break;
            case "dspGetTransitionGain":
                result.success(!aaudioOutputEnabled && dspAudioProcessor != null
                        ? (double) dspAudioProcessor.getTransitionGain() : null);
                break;
            case "setSpeed":
                setSpeed((float) ((double) ((Double) call.argument("speed"))));
                result.success(new HashMap<String, Object>());
                break;
            case "setPitch":
                setPitch((float) ((double) ((Double) call.argument("pitch"))));
                result.success(new HashMap<String, Object>());
                break;
            case "setSkipSilence":
                setSkipSilenceEnabled((Boolean) call.argument("enabled"));
                result.success(new HashMap<String, Object>());
                break;
            case "setLoopMode":
                setLoopMode((Integer) call.argument("loopMode"));
                result.success(new HashMap<String, Object>());
                break;
            case "setShuffleMode":
                setShuffleModeEnabled((Integer) call.argument("shuffleMode") == 1);
                result.success(new HashMap<String, Object>());
                break;
            case "setShuffleOrder":
                setShuffleOrder(call.argument("audioSource"));
                result.success(new HashMap<String, Object>());
                break;
            case "setAutomaticallyWaitsToMinimizeStalling":
                result.success(new HashMap<String, Object>());
                break;
            case "setCanUseNetworkResourcesForLiveStreamingWhilePaused":
                result.success(new HashMap<String, Object>());
                break;
            case "setPreferredPeakBitRate":
                result.success(new HashMap<String, Object>());
                break;
            case "seek":
                Long position = getLong(call.argument("position"));
                Integer index = call.argument("index");
                seek(position == null ? C.TIME_UNSET : position / 1000, index, result);
                break;
            case "concatenatingInsertAll":
                if (((String)call.argument("id")).length() == 0) {
                    List<MediaSource> inserted = getAudioSources(call.argument("children"));
                    player.addMediaSources(call.argument("index"), inserted);
                    loadedSources.addAll(call.argument("index"), inserted);
                    applyShuffleOrder(decodeShuffleOrder(call.argument("shuffleOrder")));
                    result.success(new HashMap<String, Object>());
                } else {
                    concatenating(call.argument("id"))
                        .addMediaSources(call.argument("index"), getAudioSources(call.argument("children")), handler, () -> result.success(new HashMap<String, Object>()));
                    concatenating(call.argument("id"))
                        .setShuffleOrder(decodeShuffleOrder(call.argument("shuffleOrder")));
                }
                break;
            case "concatenatingRemoveRange":
                if (((String)call.argument("id")).length() == 0) {
                    player.removeMediaItems(call.argument("startIndex"), call.argument("endIndex"));
                    loadedSources.subList(call.argument("startIndex"), call.argument("endIndex")).clear();
                    applyShuffleOrder(decodeShuffleOrder(call.argument("shuffleOrder")));
                    result.success(new HashMap<String, Object>());
                } else {
                    concatenating(call.argument("id"))
                        .removeMediaSourceRange(call.argument("startIndex"), call.argument("endIndex"), handler, () -> result.success(new HashMap<String, Object>()));
                    concatenating(call.argument("id"))
                        .setShuffleOrder(decodeShuffleOrder(call.argument("shuffleOrder")));
                }
                break;
            case "concatenatingMove":
                if (((String)call.argument("id")).length() == 0) {
                    player.moveMediaItem(call.argument("currentIndex"), call.argument("newIndex"));
                    MediaSource moved = loadedSources.remove((int) call.argument("currentIndex"));
                    loadedSources.add(call.argument("newIndex"), moved);
                    applyShuffleOrder(decodeShuffleOrder(call.argument("shuffleOrder")));
                    result.success(new HashMap<String, Object>());
                } else {
                    concatenating(call.argument("id"))
                        .moveMediaSource(call.argument("currentIndex"), call.argument("newIndex"), handler, () -> result.success(new HashMap<String, Object>()));
                    concatenating(call.argument("id"))
                        .setShuffleOrder(decodeShuffleOrder(call.argument("shuffleOrder")));
                }
                break;
            case "setAndroidAudioAttributes":
                setAudioAttributes(call.argument("contentType"), call.argument("flags"), call.argument("usage"));
                result.success(new HashMap<String, Object>());
                break;
            case "audioEffectSetEnabled":
                audioEffectSetEnabled(call.argument("type"), call.argument("enabled"));
                result.success(new HashMap<String, Object>());
                break;
            case "androidLoudnessEnhancerSetTargetGain":
                loudnessEnhancerSetTargetGain(call.argument("targetGain"));
                result.success(new HashMap<String, Object>());
                break;
            case "androidEqualizerGetParameters":
                result.success(equalizerAudioEffectGetParameters());
                break;
            case "androidEqualizerBandSetGain":
                equalizerBandSetGain(call.argument("bandIndex"), call.argument("gain"));
                result.success(new HashMap<String, Object>());
                break;
            default:
                result.notImplemented();
                break;
            }
        } catch (IllegalStateException e) {
            e.printStackTrace();
            result.error("Illegal state: " + e.getMessage(), e.toString(), null);
        } catch (Exception e) {
            e.printStackTrace();
            result.error("Error: " + e, e.toString(), null);
        } finally {
            broadcastPendingPlaybackEvent();
        }
    }

    private ShuffleOrder decodeShuffleOrder(List<Integer> indexList) {
        int[] shuffleIndices = new int[indexList.size()];
        for (int i = 0; i < shuffleIndices.length; i++) {
            shuffleIndices[i] = indexList.get(i);
        }
        return new DefaultShuffleOrder(shuffleIndices, random.nextLong());
    }

    @SuppressWarnings("deprecation")
    private androidx.media3.exoplayer.source.ConcatenatingMediaSource concatenating(final Object index) {
        return (androidx.media3.exoplayer.source.ConcatenatingMediaSource)mediaSources.get((String)index);
    }

    @SuppressWarnings("deprecation")
    private void setShuffleOrder(final Object json) {
        Map<?, ?> map = (Map<?, ?>)json;
        String id = mapGet(map, "id");
        MediaSource mediaSource = mediaSources.get(id);
        if (mediaSource == null) return;
        switch ((String)mapGet(map, "type")) {
        case "concatenating":
            androidx.media3.exoplayer.source.ConcatenatingMediaSource concatenatingMediaSource = (androidx.media3.exoplayer.source.ConcatenatingMediaSource)mediaSource;
            concatenatingMediaSource.setShuffleOrder(decodeShuffleOrder(mapGet(map, "shuffleOrder")));
            List<Object> children = mapGet(map, "children");
            for (Object child : children) {
                setShuffleOrder(child);
            }
            break;
        case "looping":
            setShuffleOrder(mapGet(map, "child"));
            break;
        }
    }

    private MediaSource getAudioSource(final Object json) {
        Map<?, ?> map = (Map<?, ?>)json;
        String id = (String)map.get("id");
        MediaSource mediaSource = mediaSources.get(id);
        if (mediaSource == null) {
            mediaSource = decodeAudioSource(map);
            mediaSources.put(id, mediaSource);
        }
        return mediaSource;
    }

    private DefaultExtractorsFactory buildExtractorsFactory(Map<?, ?> options) {
        DefaultExtractorsFactory extractorsFactory = new DefaultExtractorsFactory();
        boolean constantBitrateSeekingEnabled = true;
        boolean constantBitrateSeekingAlwaysEnabled = false;
        int mp3Flags = 0;
        if (options != null) {
            Map<?, ?> androidExtractorOptions = (Map<?, ?>)options.get("androidExtractorOptions");
            if (androidExtractorOptions != null) {
                constantBitrateSeekingEnabled = (Boolean)androidExtractorOptions.get("constantBitrateSeekingEnabled");
                constantBitrateSeekingAlwaysEnabled = (Boolean)androidExtractorOptions.get("constantBitrateSeekingAlwaysEnabled");
                mp3Flags = (Integer)androidExtractorOptions.get("mp3Flags");
            }
        }
        extractorsFactory.setConstantBitrateSeekingEnabled(constantBitrateSeekingEnabled);
        extractorsFactory.setConstantBitrateSeekingAlwaysEnabled(constantBitrateSeekingAlwaysEnabled);
        extractorsFactory.setMp3ExtractorFlags(mp3Flags);
        return extractorsFactory;
    }

    @SuppressWarnings("deprecation")
    private MediaSource decodeAudioSource(final Object json) {
        Map<?, ?> map = (Map<?, ?>)json;
        String id = (String)map.get("id");
        switch ((String)map.get("type")) {
        case "progressive":
            return new ProgressiveMediaSource.Factory(buildDataSourceFactory(mapGet(map, "headers")), buildExtractorsFactory(mapGet(map, "options")))
                    .createMediaSource(new MediaItem.Builder()
                            .setUri(Uri.parse((String)map.get("uri")))
                            .setTag(id)
                            .build());
        case "dash":
            return new DashMediaSource.Factory(buildDataSourceFactory(mapGet(map, "headers")))
                    .createMediaSource(new MediaItem.Builder()
                            .setUri(Uri.parse((String)map.get("uri")))
                            .setMimeType(MimeTypes.APPLICATION_MPD)
                            .setTag(id)
                            .build());
        case "hls":
            return new HlsMediaSource.Factory(buildDataSourceFactory(mapGet(map, "headers")))
                    .createMediaSource(new MediaItem.Builder()
                            .setUri(Uri.parse((String)map.get("uri")))
                            .setMimeType(MimeTypes.APPLICATION_M3U8)
                            .setTag(id)
                            .build());
        case "silence":
            return new SilenceMediaSource.Factory()
                    .setDurationUs(getLong(map.get("duration")))
                    .setTag(id)
                    .createMediaSource();
        case "concatenating":
            return new androidx.media3.exoplayer.source.ConcatenatingMediaSource(
                    false, // isAtomic
                    (Boolean)map.get("useLazyPreparation"),
                    decodeShuffleOrder(mapGet(map, "shuffleOrder")),
                    getAudioSourcesArray(map.get("children")));
        case "clipping":
            Long start = getLong(map.get("start"));
            Long end = getLong(map.get("end"));
            return new ClippingMediaSource(getAudioSource(map.get("child")),
                    start != null ? start : 0,
                    end != null ? end : C.TIME_END_OF_SOURCE);
        case "looping":
            Integer count = (Integer)map.get("count");
            MediaSource looperChild = getAudioSource(map.get("child"));
            MediaSource[] looperChildren = new MediaSource[count];
            for (int i = 0; i < looperChildren.length; i++) {
                looperChildren[i] = looperChild;
            }
            return new androidx.media3.exoplayer.source.ConcatenatingMediaSource(looperChildren);
        default:
            throw new IllegalArgumentException("Unknown AudioSource type: " + map.get("type"));
        }
    }

    private MediaSource[] getAudioSourcesArray(final Object json) {
        List<MediaSource> mediaSources = getAudioSources(json);
        MediaSource[] mediaSourcesArray = new MediaSource[mediaSources.size()];
        mediaSources.toArray(mediaSourcesArray);
        return mediaSourcesArray;
    }

    private List<MediaSource> getAudioSources(final Object json) {
        if (!(json instanceof List)) throw new RuntimeException("List expected: " + json);
        List<?> audioSources = (List<?>)json;
        List<MediaSource> mediaSources = new ArrayList<MediaSource>();
        for (int i = 0 ; i < audioSources.size(); i++) {
            mediaSources.add(getAudioSource(audioSources.get(i)));
        }
        return mediaSources;
    }

    // Android AudioEffects (Equalizer, LoudnessEnhancer) attach to the
    // AudioTrack audioSessionId and therefore do not affect AAudioAudioSink
    // direct output.
    private AudioEffect decodeAudioEffect(final Object json, int audioSessionId) {
        Map<?, ?> map = (Map<?, ?>)json;
        String type = (String)map.get("type");
        switch (type) {
        case "AndroidLoudnessEnhancer":
            int targetGain = (int)Math.round((((Double)map.get("targetGain")) * 100.0)); // target gain needs to be provided in milliBel, the user provides the value in deciBel
            LoudnessEnhancer loudnessEnhancer = new LoudnessEnhancer(audioSessionId);
            loudnessEnhancer.setTargetGain(targetGain);
            return loudnessEnhancer;
        case "AndroidEqualizer":
            Equalizer equalizer = new Equalizer(0, audioSessionId);
            return equalizer;
        default:
            throw new IllegalArgumentException("Unknown AudioEffect type: " + map.get("type"));
        }
    }

    private void clearAudioEffects() {
        for (Iterator<AudioEffect> it = audioEffects.iterator(); it.hasNext();) {
            AudioEffect audioEffect = it.next();
            audioEffect.release();
            it.remove();
        }
        audioEffectsMap.clear();
    }

    private DataSource.Factory buildDataSourceFactory(Map<?, ?> headers) {
        final Map<String, String> stringHeaders = castToStringMap(headers);
        String userAgent = null;
        if (stringHeaders != null) {
            userAgent = stringHeaders.remove("User-Agent");
            if (userAgent == null) {
                userAgent = stringHeaders.remove("user-agent");
            }
        }
        if (userAgent == null) {
            userAgent = Util.getUserAgent(context, "just_audio");
        }
        DefaultHttpDataSource.Factory httpDataSourceFactory = new DefaultHttpDataSource.Factory()
            .setUserAgent(userAgent)
            .setAllowCrossProtocolRedirects(true);
        if (stringHeaders != null && stringHeaders.size() > 0) {
            httpDataSourceFactory.setDefaultRequestProperties(stringHeaders);
        }
        return new DefaultDataSource.Factory(context, httpDataSourceFactory);
    }

    private void load(final List<MediaSource> mediaSources, ShuffleOrder shuffleOrder, final long initialPosition, final Integer initialIndex, final Result result) {
        if (dspAudioProcessor != null) {
            dspAudioProcessor.clearGainCurve();
        }
        currentIndex = initialIndex != null ? initialIndex : 0;
        final ProcessingState oldState = processingState;
        processingState = ProcessingState.loading;
        switch (oldState) {
        case idle:
            break;
        case loading:
            abortExistingConnection(false);
            player.stop();
            break;
        default:
            player.stop();
            break;
        }
        prepareResult = result;
        updatePosition();
        errorCode = null;
        errorMessage = null;
        enqueuePlaybackEvent();
        int windowIndex = initialIndex != null ? initialIndex : 0;
        player.setMediaSources(mediaSources, windowIndex, initialPosition);
        loadedSources.clear();
        loadedSources.addAll(mediaSources);
        applyShuffleOrder(shuffleOrder);
        player.prepare();
    }

    /**
     * Pulsr fork: stores the 24/32-bit float-output preference and asks the
     * stable sink wrapper to swap its inner backend on the playback thread.
     * Returns true when the request was honoured exactly, false when the
     * platform forced a safe degradation to the existing 16-bit path.
     */
    private boolean applyFloatOutput(boolean enabled) {
        boolean effective = enabled;
        boolean changed = floatOutputEnabled != effective;
        floatOutputEnabled = effective;
        if (changed && sinkWrapper != null) {
            // Only an explicit float enable may retry a rejected float path.
            if (effective) sinkWrapper.clearFloatFallback();
            sinkWrapper.requestModeChange();
        }
        return effective == enabled;
    }

    private boolean applyLowPowerRoute(boolean enabled) {
        boolean changed = lowPowerRouteEnabled != enabled;
        lowPowerRouteEnabled = enabled;
        if (changed && sinkWrapper != null) {
            sinkWrapper.requestModeChange(true);
        }
        return true;
    }

    private void applyShuffleOrder(ShuffleOrder order) {
        outputShuffleOrder = order;
        player.setShuffleOrder(order);
    }

    private void ensurePlayerInitialized() {
        if (player == null) {
            // Pulsr fork: one stable sink wrapper owns the inner backend (and
            // its DSP processor) for the lifetime of the player. Output-mode
            // changes swap only that backend on the playback thread.
            PulsrAudioSink sink = new PulsrAudioSink(
                    context,
                    () -> aaudioOutputEnabled,
                    () -> aaudioPreferExclusive,
                    () -> aaudioTargetBufferMs,
                    () -> floatOutputEnabled,
                    () -> lowPowerRouteEnabled,
                    () -> player,
                    this::onActiveDspProcessorChanged,
                    new PulsrAudioSink.FallbackListener() {
                        @Override
                        public void onAaudioRejected(String reason, Exception cause) {
                            onAaudioOutputRejected(reason, cause);
                        }

                        @Override
                        public void onFloatRejected(String reason, Exception cause) {
                            onFloatOutputRejected(reason, cause);
                        }

                        @Override
                        public void onSinkReset() {
                            AudioPlayer.this.onSinkReset();
                        }

                        @Override
                        public void onAaudioSuspended(String reason, boolean suspended) {
                            // Do NOT clear aaudioOutputEnabled: that flag holds
                            // the user's setting, unlike onAaudioOutputRejected.
                            final boolean aaudioActive = !suspended && aaudioOutputEnabled;
                            final boolean floatActive = !aaudioActive && floatOutputEnabled;
                            notifyOutputModeToDart(reason, aaudioActive, floatActive);
                        }

                        @Override
                        public void onTapSrcFailed(Exception cause) {
                            AudioPlayer.this.onTapSrcFailed(cause);
                        }
                    });
            sinkWrapper = sink;
            DefaultRenderersFactory renderersFactoryImpl = new DefaultRenderersFactory(context) {
                @Override
                protected AudioSink buildAudioSink(Context context, boolean enableFloatOutput,
                        boolean enableAudioTrackPlaybackParams) {
                    sink.setEnableAudioTrackPlaybackParams(enableAudioTrackPlaybackParams);
                    return sink;
                }
            };
            // The wrapper selects float/16-bit/AAudio per configure, so let the
            // renderers factory report float capability unconditionally.
            renderersFactoryImpl.setEnableAudioFloatOutput(true);
            renderersFactoryImpl.setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_PREFER);
            RenderersFactory renderersFactory = (eventHandler, videoListener, audioListener, textOutput, metadataOutput) -> {
                Renderer[] defaultRenderers = renderersFactoryImpl
                    .createRenderers(eventHandler, videoListener, audioListener, textOutput, metadataOutput);
                Renderer[] allRenderers = Arrays.copyOf(defaultRenderers, defaultRenderers.length + 1);
                allRenderers[defaultRenderers.length] = new ObserverRenderer();
                return allRenderers;
            };
            ExoPlayer.Builder builder = new ExoPlayer.Builder(context, renderersFactory);
            builder.setUseLazyPreparation(useLazyPreparation);
            if (loadControl != null) {
                builder.setLoadControl(loadControl);
            }
            if (livePlaybackSpeedControl != null) {
                builder.setLivePlaybackSpeedControl(livePlaybackSpeedControl);
            }
            player = builder.build();
            PulsrOutputRouting.register(player);
            // Pulsr fork: sample-accurate seeking. EXACT forces the decoder to
            // pre-roll from the previous sync point and discard up to the
            // requested sample, giving frame-accurate (0-sample error) seeks
            // on local formats - the Poweramp playback-engine behaviour.
            player.setSeekParameters(androidx.media3.exoplayer.SeekParameters.EXACT);

            player.setTrackSelectionParameters(
                player.getTrackSelectionParameters()
                    .buildUpon()
                    .setAudioOffloadPreferences(audioOffloadPreferences)
                    .build()
            );
            setAudioSessionId(player.getAudioSessionId());
            player.addListener(this);
        }
    }

    /** Called by the sink wrapper whenever its active DSP processor changes. */
    void onActiveDspProcessorChanged(NativeDspAudioProcessor processor) {
        dspAudioProcessor = processor;
        if (processor != null) {
            processor.setTapSrcTargetRate(tapSrcFailed ? 0 : tapSrcTargetRate);
        }
    }

    /** Sink reset clears its own latch; keep the player-level latch in step. */
    void onSinkReset() {
        tapSrcFailed = false;
    }

    /** Latches tap-SRC failure so subsequent processors keep source rate until reset. */
    void onTapSrcFailed(Exception cause) {
        tapSrcFailed = true;
        final NativeDspAudioProcessor processor = dspAudioProcessor;
        if (processor != null) {
            processor.setTapSrcTargetRate(0);
        }
    }

    /** Called on the playback thread when AAudio failed; fall back in place. */
    private void onAaudioOutputRejected(String reason, Exception cause) {
        clearAaudioProbeCache();
        boolean wasEnabled = aaudioOutputEnabled;
        aaudioOutputEnabled = false;
        Log.w(TAG, "AAudio output rejected (" + reason + "); using AudioTrack path", cause);
        if (wasEnabled) {
            notifyOutputModeToDart(reason, false, floatOutputEnabled);
        }
    }

    /** Called on the playback thread when a float swap failed; report it. */
    private void onFloatOutputRejected(String reason, Exception cause) {
        floatOutputEnabled = false;
        Log.w(TAG, "Float output rejected (" + reason + "); using PCM16 precision fallback", cause);
        notifyOutputModeToDart(reason, aaudioOutputEnabled, false);
    }

    /**
     * Native -> Dart notification so the app can reflect the effective output
     * mode (e.g. a settings toggle that fell back to the standard sink).
     */
    private void notifyOutputModeToDart(String reason, boolean aaudioActive,
            boolean floatActive) {
        handler.post(() -> {
            try {
                methodChannel.invokeMethod("dspOutputModeEffect", mapOf(
                        "aaudioActive", aaudioActive,
                        "floatActive", floatActive,
                        "reason", reason));
            } catch (RuntimeException ignored) {
                // Flutter engine detached; the preference is re-pushed on the
                // next activation anyway.
            }
        });
    }

    private void setAudioAttributes(int contentType, int flags, int usage) {
        AudioAttributes.Builder builder = new AudioAttributes.Builder();
        builder.setContentType(contentType);
        builder.setFlags(flags);
        builder.setUsage(usage);
        //builder.setAllowedCapturePolicy((Integer)json.get("allowedCapturePolicy"));
        AudioAttributes audioAttributes = builder.build();
        if (processingState == ProcessingState.loading) {
            // audio attributes should be set either before or after loading to
            // avoid an ExoPlayer glitch.
            pendingAudioAttributes = audioAttributes;
        } else {
            player.setAudioAttributes(audioAttributes, false);
        }
    }

    private void audioEffectSetEnabled(String type, boolean enabled) {
        AudioEffect effect = audioEffectsMap.get(type);
        if (effect != null) effect.setEnabled(enabled);
    }

    private void loudnessEnhancerSetTargetGain(double targetGain) {
        AudioEffect effect = audioEffectsMap.get("AndroidLoudnessEnhancer");
        if (!(effect instanceof LoudnessEnhancer)) return;
        int targetGainMillibels = (int)Math.round(targetGain * 100.0); // target gain needs to be provided in milliBel, the user provides the value in deciBel
        ((LoudnessEnhancer) effect).setTargetGain(targetGainMillibels);
    }

    private Map<String, Object> equalizerAudioEffectGetParameters() {
        AudioEffect effect = audioEffectsMap.get("AndroidEqualizer");
        if (!(effect instanceof Equalizer)) {
            return new HashMap<String, Object>();
        }
        Equalizer equalizer = (Equalizer) effect;
        ArrayList<Object> rawBands = new ArrayList<>();
        for (short i = 0; i < equalizer.getNumberOfBands(); i++) {
            rawBands.add(mapOf(
                "index", i,
                "lowerFrequency", (double)equalizer.getBandFreqRange(i)[0] / 1000.0, // returns a value in milliHertz, we want Hertz
                "upperFrequency", (double)equalizer.getBandFreqRange(i)[1] / 1000.0, // returns a value in milliHertz, we want Hertz
                "centerFrequency", (double)equalizer.getCenterFreq(i) / 1000.0, // returns a value in milliHertz, we want Hertz
                "gain", equalizer.getBandLevel(i) / 100.0 // returns a value in milliBel, we want deciBel
            ));
        }
        return mapOf(
            "parameters", mapOf(
                "minDecibels", equalizer.getBandLevelRange()[0] / 100.0, // returns a value in milliBel, we want deciBel
                "maxDecibels", equalizer.getBandLevelRange()[1] / 100.0, // returns a value in milliBel, we want deciBel
                "bands", rawBands
            )
        );
    }

    private void equalizerBandSetGain(int bandIndex, double gain) {
        AudioEffect effect = audioEffectsMap.get("AndroidEqualizer");
        if (!(effect instanceof Equalizer)) return;
        ((Equalizer) effect).setBandLevel((short)bandIndex, (short)(Math.round(gain * 100.0))); // target gain needs to be provided in milliBel, the user provides the value in deciBel
    }

    /// Creates an event based on the current state.
    private Map<String, Object> createPlaybackEvent() {
        final Map<String, Object> event = new HashMap<String, Object>();
        Long duration = getDuration() == C.TIME_UNSET ? null : (1000 * getDuration());
        bufferedPosition = player != null ? player.getBufferedPosition() : 0L;
        event.put("processingState", processingState.ordinal());
        event.put("updatePosition", 1000 * updatePosition);
        event.put("updateTime", updateTime);
        event.put("bufferedPosition", 1000 * Math.max(updatePosition, bufferedPosition));
        event.put("icyMetadata", collectIcyMetadata());
        event.put("duration", duration);
        event.put("currentIndex", currentIndex);
        event.put("androidAudioSessionId", audioSessionId);
        event.put("errorCode", errorCode);
        event.put("errorMessage", errorMessage);
        return event;
    }

    // Broadcast the pending playback event if it was set.
    private void broadcastPendingPlaybackEvent() {
        if (pendingPlaybackEvent != null) {
            eventChannel.success(pendingPlaybackEvent);
            pendingPlaybackEvent = null;
        }
    }

    // Set a pending playback event that should be broadcast at
    // a later time. If we're in a Flutter method call, it will
    // be broadcast just before that method call returns. If
    // we're in an asynchronous callback, it is up to the caller
    // to eventually broadcast that event via
    // broadcastPendingPlaybackEvent.
    //
    // If this is called multiple times before
    // broadcastPendingPlaybackEvent, only the last event is
    // broadcast.
    private void enqueuePlaybackEvent() {
        pendingPlaybackEvent = createPlaybackEvent();
    }

    // Broadcasts a new event immediately.
    private void broadcastImmediatePlaybackEvent() {
        enqueuePlaybackEvent();
        broadcastPendingPlaybackEvent();
    }

    private Map<String, Object> collectIcyMetadata() {
        final Map<String, Object> icyData = new HashMap<>();
        if (icyInfo != null) {
            final Map<String, String> info = new HashMap<>();
            info.put("title", icyInfo.title);
            info.put("url", icyInfo.url);
            icyData.put("info", info);
        }
        if (icyHeaders != null) {
            final Map<String, Object> headers = new HashMap<>();
            headers.put("bitrate", icyHeaders.bitrate);
            headers.put("genre", icyHeaders.genre);
            headers.put("name", icyHeaders.name);
            headers.put("metadataInterval", icyHeaders.metadataInterval);
            headers.put("url", icyHeaders.url);
            headers.put("isPublic", icyHeaders.isPublic);
            icyData.put("headers", headers);
        }
        return icyData;
    }

    private long getCurrentPosition() {
        if (processingState == ProcessingState.idle || processingState == ProcessingState.loading) {
            long pos = player.getCurrentPosition();
            if (pos < 0) pos = 0;
            return pos;
        } else if (seekPos != null && seekPos != C.TIME_UNSET) {
            return seekPos;
        } else {
            return player.getCurrentPosition();
        }
    }

    private long getDuration() {
        if (processingState == ProcessingState.idle || processingState == ProcessingState.loading || player == null) {
            return C.TIME_UNSET;
        } else {
            return player.getDuration();
        }
    }

    private void sendError(int errorCode, String errorMsg, Object details) {
        sendError(errorCode, errorMsg, details, true);
    }

    private void sendError(int errorCode, String errorMsg, Object details, boolean switchToIdle) {
        eventChannel.error(String.valueOf(errorCode), errorMsg, details);
        this.errorCode = errorCode;
        this.errorMessage = errorMsg;
        if (switchToIdle) {
            processingState = ProcessingState.idle;
            // A seek pending on this player would otherwise never complete
            // (the state transitions it waits for cannot happen after an error).
            abortSeek();
        }
        broadcastImmediatePlaybackEvent();
        if (prepareResult != null) {
            prepareResult.error(String.valueOf(errorCode), errorMsg, details);
            prepareResult = null;
        }
    }

    public void play(Result result) {
        if (player.getPlayWhenReady()) {
            result.success(new HashMap<String, Object>());
            return;
        }
        if (playResult != null) {
            playResult.success(new HashMap<String, Object>());
        }
        playResult = result;
        player.setPlayWhenReady(true);
        updatePosition();
        if (processingState == ProcessingState.completed && playResult != null) {
            playResult.success(new HashMap<String, Object>());
            playResult = null;
        }
    }

    public void pause() {
        if (!player.getPlayWhenReady()) return;
        player.setPlayWhenReady(false);
        updatePosition();
        enqueuePlaybackEvent();
        if (playResult != null) {
            playResult.success(new HashMap<String, Object>());
            playResult = null;
        }
    }

    public void setVolume(final float volume) {
        player.setVolume(volume);
    }

    public void setSpeed(final float speed) {
        PlaybackParameters params = player.getPlaybackParameters();
        if (params.speed == speed) return;
        player.setPlaybackParameters(new PlaybackParameters(speed, params.pitch));
        if (player.getPlayWhenReady())
            updatePosition();
        enqueuePlaybackEvent();
    }

    public void setPitch(final float pitch) {
        PlaybackParameters params = player.getPlaybackParameters();
        if (params.pitch == pitch) return;
        player.setPlaybackParameters(new PlaybackParameters(params.speed, pitch));
        enqueuePlaybackEvent();
    }

    public void setSkipSilenceEnabled(final boolean enabled) {
        player.setSkipSilenceEnabled(enabled);
    }

    public void setLoopMode(final int mode) {
        player.setRepeatMode(mode);
    }

    public void setShuffleModeEnabled(final boolean enabled) {
        player.setShuffleModeEnabled(enabled);
    }

    public void seek(final long position, final Integer index, final Result result) {
        if (processingState == ProcessingState.idle || processingState == ProcessingState.loading) {
            result.success(new HashMap<String, Object>());
            return;
        }
        abortSeek();
        seekPos = position;
        seekResult = result;
        try {
            int windowIndex = index != null ? index : player.getCurrentMediaItemIndex();
            player.seekTo(windowIndex, position);
        } catch (RuntimeException e) {
            seekResult = null;
            seekPos = null;
            throw e;
        }
    }

    public void dispose() {
        disposed = true;
        aaudioRequestGeneration++;
        methodChannel.setMethodCallHandler(null);
        unregisterRouteChangeCallback();
        if (processingState == ProcessingState.loading) {
            abortExistingConnection(true);
        }
        if (playResult != null) {
            playResult.success(new HashMap<String, Object>());
            playResult = null;
        }
        abortSeek();
        mediaSources.clear();
        loadedSources.clear();
        clearAudioEffects();
        if (player != null) {
            PulsrOutputRouting.unregister(player);
            player.release();
            player = null;
            processingState = ProcessingState.idle;
            broadcastImmediatePlaybackEvent();
        }
        // The renderer release above normally releases the sink wrapper; do it
        // again defensively (idempotent) so the routing registry and the
        // processor's native engine are always torn down.
        OutputSinkControl sink = sinkWrapper;
        sinkWrapper = null;
        if (sink != null) sink.release();
        dspAudioProcessor = null;
        tapSrcFailed = false;
        // bufferWatcher, ObserverRenderer and the fallback runnables all hold
        // this AudioPlayer; leaving them queued leaks the disposed player and
        // keeps polling a released ExoPlayer.
        handler.removeCallbacksAndMessages(null);
        eventChannel.endOfStream();
        dataEventChannel.endOfStream();
    }

    private void abortSeek() {
        if (seekResult != null) {
            try {
                seekResult.success(new HashMap<String, Object>());
            } catch (RuntimeException e) {
                // Result already sent
            }
            seekResult = null;
            seekPos = null;
        }
    }

    private void abortExistingConnection(boolean switchToIdle) {
        sendError(ERROR_ABORT, "Connection aborted", null, switchToIdle);
    }

    // Dart can't distinguish between int sizes so
    // Flutter may send us a Long or an Integer
    // depending on the number of bits required to
    // represent it.
    public static Long getLong(Object o) {
        return (o == null || o instanceof Long) ? (Long)o : Long.valueOf(((Integer)o).intValue());
    }

    @SuppressWarnings("unchecked")
    static <T> T mapGet(Object o, String key) {
        if (o instanceof Map) {
            return (T) ((Map<?, ?>)o).get(key);
        } else {
            return null;
        }
    }

    static Map<String, Object> mapOf(Object... args) {
        Map<String, Object> map = new HashMap<>();
        for (int i = 0; i < args.length; i += 2) {
            map.put((String)args[i], args[i + 1]);
        }
        return map;
    }

    static Map<String, String> castToStringMap(Map<?, ?> map) {
        if (map == null) return null;
        Map<String, String> map2 = new HashMap<>();
        for (Object key : map.keySet()) {
            map2.put((String)key, (String)map.get(key));
        }
        return map2;
    }

    enum ProcessingState {
        idle,
        loading,
        buffering,
        ready,
        completed
    }

    public class ObserverRenderer extends NoSampleRenderer {
        private long lastPosUs = 0L;
        private int consecutivePosCount = 0;

        @Override
        public void render(long positionUs, long elapsedRealtimeUs) {
            if (positionUs == lastPosUs) {
                consecutivePosCount++;
            } else {
                if (consecutivePosCount >= 3) {
                    handler.post(() -> {
                        if (updatePositionIfChanged()) {
                            broadcastImmediatePlaybackEvent();
                        }
                    });
                }
                consecutivePosCount = 0;
            }
            lastPosUs = positionUs;
        }

        @Override
        public String getName() {
            return "ObserverRenderer";
        }
    }
}
