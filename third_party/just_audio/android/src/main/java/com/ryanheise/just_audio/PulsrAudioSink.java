package com.ryanheise.just_audio;

import android.content.Context;
import android.media.AudioDeviceInfo;
import android.os.Build;
import android.util.Log;

import androidx.annotation.Nullable;
import androidx.media3.common.AudioAttributes;
import androidx.media3.common.AuxEffectInfo;
import androidx.media3.common.C;
import androidx.media3.common.Format;
import androidx.media3.common.MimeTypes;
import androidx.media3.common.PlaybackParameters;
import androidx.media3.common.util.Clock;
import androidx.media3.common.util.UnstableApi;
import androidx.media3.common.util.Util;
import androidx.media3.exoplayer.ExoPlayer;
import androidx.media3.exoplayer.analytics.PlayerId;
import androidx.media3.exoplayer.audio.AudioOffloadSupport;
import androidx.media3.exoplayer.audio.AudioSink;
import androidx.media3.exoplayer.audio.DefaultAudioSink;
import androidx.media3.exoplayer.audio.DefaultAudioTrackBufferSizeProvider;

import java.nio.ByteBuffer;

/**
 * Pulsr fork: stable Media3 sink whose inner backend can be swapped live.
 *
 * <p>Changing the output mode (16-bit &lt;-&gt; float &lt;-&gt; AAudio Direct) used to
 * release the whole ExoPlayer and re-prepare the media source, which restarted
 * the decoder/HTTP fetch, interrupted playback and could drop pending Dart
 * futures. The renderer now keeps this wrapper for the lifetime of the player
 * and only the inner sink is rebuilt. A swap requested from the app thread is
 * delivered through {@link ExoPlayer#createMessage} so it runs on the playback
 * thread, serialised with renderer calls; an AAudio failure inside configure or
 * handleBuffer falls back to the DefaultAudioSink in place and retries.
 *
 * <p>The wrapper caches every sink setting the renderer applies so a fresh
 * inner sink can be configured with the same state (listener, attributes,
 * session, volume, parameters, skip-silence, preferred device, EOS).
 */
@UnstableApi
final class PulsrAudioSink implements AudioSink, OutputSinkControl {
    private static final String TAG = "PulsrAudioSink";

    private enum Mode { DEFAULT, FLOAT, AAUDIO }

    /** Small functional interfaces (avoid java.util.function below API 24). */
    interface BooleanFlag { boolean get(); }
    interface IntFlag { int get(); }
    interface PlayerSupplier { ExoPlayer get(); }
    interface ProcessorListener { void onActiveProcessorChanged(NativeDspAudioProcessor processor); }
    interface FallbackListener {
        void onAaudioRejected(String reason, Exception cause);

        void onFloatRejected(String reason, Exception cause);

        default void onAaudioSuspended(String reason, boolean suspended) {}

        default void onTapSrcFailed(Exception cause) {}

        default void onSinkReset() {}
    }

    @Override
    public void clearTapSrcFailed() {
        tapSrcFailed = false;
    }

    boolean isTapSrcFailed() {
        return tapSrcFailed;
    }

    interface InnerFactory {
        Inner create(boolean aaudio, boolean floatMode);
    }

    /** Concrete refs for the routing registry plus the DSP processor (if any). */
    static final class Inner {
        final AudioSink sink;
        @Nullable final DefaultAudioSink defaultSink;
        @Nullable final AAudioAudioSink nativeSink;
        @Nullable final NativeDspAudioProcessor processor;
        final boolean lowPowerBypassed;

        Inner(AudioSink sink, @Nullable DefaultAudioSink defaultSink,
              @Nullable AAudioAudioSink nativeSink,
              @Nullable NativeDspAudioProcessor processor) {
            this(sink, defaultSink, nativeSink, processor, false);
        }

        Inner(AudioSink sink, @Nullable DefaultAudioSink defaultSink,
              @Nullable AAudioAudioSink nativeSink,
              @Nullable NativeDspAudioProcessor processor,
              boolean lowPowerBypassed) {
            this.sink = sink;
            this.defaultSink = defaultSink;
            this.nativeSink = nativeSink;
            this.processor = processor;
            this.lowPowerBypassed = lowPowerBypassed;
        }
    }

    private final Context context;
    private final BooleanFlag aaudioEnabled;
    private final BooleanFlag preferExclusive;
    private final IntFlag targetBufferMs;
    private final BooleanFlag floatEnabled;
    private final BooleanFlag lowPowerRouteEnabled;
    private final PlayerSupplier playerSupplier;
    private final ProcessorListener processorListener;
    private final FallbackListener fallbackListener;
    @Nullable private final InnerFactory innerFactory;

    // State the renderer has applied; replayed onto every new inner sink.
    @Nullable private Listener listener;
    @Nullable private PlayerId playerId;
    @Nullable private Clock clock;
    @Nullable private AudioAttributes audioAttributes;
    private volatile int audioSessionId = C.AUDIO_SESSION_ID_UNSET;
    @Nullable private AuxEffectInfo auxEffectInfo;
    @Nullable private AudioDeviceInfo preferredDevice;
    private volatile PlaybackParameters playbackParameters = PlaybackParameters.DEFAULT;
    private volatile boolean skipSilenceEnabled;
    private volatile float volume = 1f;
    private volatile boolean playWhenReady;
    private volatile boolean tunnelingEnabled;
    private volatile long outputStreamOffsetUs = C.TIME_UNSET;
    private volatile int offloadMode = OFFLOAD_MODE_DISABLED;
    private volatile int offloadDelayFrames;
    private volatile int offloadPaddingFrames;
    private volatile boolean enableAudioTrackPlaybackParams;
    private volatile boolean released;
    private volatile boolean precisionFallback;
    private volatile boolean tapSrcFailed;
    private volatile boolean pendingModeRequested;
    private volatile boolean pendingForce;
    private volatile boolean aaudioSuspendedByParams;
    private volatile String lastSuspensionReason = "speed_requires_audiotrack";
    private volatile int lastReportedFormatSupport = -1;
    @Nullable private NativeDspAudioProcessor continuousState;

    private boolean hasStagedInput() {
        final AudioSink current = inner;
        return current instanceof FloatDspAudioSink && ((FloatDspAudioSink) current).hasStagedInput()
                || current instanceof AAudioAudioSink && ((AAudioAudioSink) current).hasStagedInput();
    }
    private volatile int[] decodedPcm = new int[] {0, 0, 0};

    int[] decodedPcmSnapshot() { return decodedPcm.clone(); }
    boolean isPlayingForTelemetry() { return playWhenReady && format != null && !released; }
    boolean hasConfiguredStreamForTelemetry() { return format != null && !released; }

    /**
     * Decoded input PCM encoding of the configured stream (Media3
     * {@code C.ENCODING_PCM_*}), or {@code C.ENCODING_INVALID} before the first
     * configure. Reported as element [3] of {@code PulsrOutputRouting.snapshot()}.
     */
    int inputPcmEncodingForTelemetry() {
        final Format current = format;
        return current == null ? C.ENCODING_INVALID : current.pcmEncoding;
    }

    /**
     * True while the active inner sink passes decoded integer PCM through
     * untouched instead of staging it as float. Reported as element [4] of
     * {@code PulsrOutputRouting.snapshot()}. The AAudio backend never runs the
     * Media3 float/DSP wrapper, so it always reports false here.
     */
    boolean integerBypassActiveForTelemetry() {
        final Inner current = currentInner;
        return current != null && current.sink instanceof FloatDspAudioSink
                && ((FloatDspAudioSink) current.sink).isBitPerfectIntegerBypassActive();
    }

    boolean isLowPowerBypassActiveForTelemetry() {
        final Inner current = currentInner;
        return current != null && current.lowPowerBypassed;
    }

    /**
     * True when {@code sink} is this wrapper's live inner backend (AudioTrack -
     * DEFAULT/FLOAT - or AAudio). Used by routing telemetry to attribute the
     * measured stream back to its player. Best effort: {@code currentInner} is
     * written on the playback thread, so the reader may observably lag a swap.
     */
    boolean ownsInnerSink(@Nullable Object sink) {
        final Inner current = currentInner;
        return current != null && sink != null
                && (current.defaultSink == sink || current.nativeSink == sink);
    }

    // Current configuration and inner sink.
    @Nullable private volatile AudioSinkConfig lastConfig;
    @Nullable private volatile Format format;
    private volatile int bufferSize;
    @Nullable private int[] outputChannels;
    private volatile boolean endOfStreamQueued;
    // Written on the playback thread, read from telemetry/polling threads:
    // volatile so a cross-thread read cannot pair a stale sink with a new mode.
    @Nullable private volatile Inner currentInner;
    @Nullable private volatile Mode mode;
    @Nullable private volatile AudioSink inner;
    private volatile boolean currentInnerSkippedForLowPower = false;

    PulsrAudioSink(Context context, BooleanFlag aaudioEnabled, BooleanFlag preferExclusive,
            IntFlag targetBufferMs, BooleanFlag floatEnabled, PlayerSupplier playerSupplier,
            ProcessorListener processorListener, FallbackListener fallbackListener) {
        this(context, aaudioEnabled, preferExclusive, targetBufferMs, floatEnabled,
                () -> false, playerSupplier, processorListener, fallbackListener, null);
    }

    PulsrAudioSink(Context context, BooleanFlag aaudioEnabled, BooleanFlag preferExclusive,
            IntFlag targetBufferMs, BooleanFlag floatEnabled, BooleanFlag lowPowerRouteEnabled,
            PlayerSupplier playerSupplier, ProcessorListener processorListener,
            FallbackListener fallbackListener) {
        this(context, aaudioEnabled, preferExclusive, targetBufferMs, floatEnabled,
                lowPowerRouteEnabled, playerSupplier, processorListener, fallbackListener, null);
    }

    PulsrAudioSink(Context context, BooleanFlag aaudioEnabled, BooleanFlag preferExclusive,
            IntFlag targetBufferMs, BooleanFlag floatEnabled, PlayerSupplier playerSupplier,
            ProcessorListener processorListener, FallbackListener fallbackListener,
            @Nullable InnerFactory innerFactory) {
        this(context, aaudioEnabled, preferExclusive, targetBufferMs, floatEnabled,
                () -> false, playerSupplier, processorListener, fallbackListener, innerFactory);
    }

    PulsrAudioSink(Context context, BooleanFlag aaudioEnabled, BooleanFlag preferExclusive,
            IntFlag targetBufferMs, BooleanFlag floatEnabled, BooleanFlag lowPowerRouteEnabled,
            PlayerSupplier playerSupplier, ProcessorListener processorListener,
            FallbackListener fallbackListener, @Nullable InnerFactory innerFactory) {
        this.context = context;
        this.aaudioEnabled = aaudioEnabled;
        this.preferExclusive = preferExclusive;
        this.targetBufferMs = targetBufferMs;
        this.floatEnabled = floatEnabled;
        this.lowPowerRouteEnabled = lowPowerRouteEnabled != null ? lowPowerRouteEnabled : () -> false;
        this.playerSupplier = playerSupplier;
        this.processorListener = processorListener;
        this.fallbackListener = fallbackListener;
        this.innerFactory = innerFactory;
    }

    void setEnableAudioTrackPlaybackParams(boolean enabled) {
        enableAudioTrackPlaybackParams = enabled;
    }

    boolean aaudioBlockedByParams() {
        return (playbackParameters != null && !PlaybackParameters.DEFAULT.equals(playbackParameters))
                || skipSilenceEnabled;
    }

    private String suspensionReasonForParams() {
        if (playbackParameters != null && !PlaybackParameters.DEFAULT.equals(playbackParameters)) {
            return "speed_requires_audiotrack";
        }
        return "skip_silence_requires_audiotrack";
    }

    // VERIFY: speed toggle in bit-perfect mode on a physical device switches cleanly between AAudio and AudioTrack.
    private Mode desiredMode() {
        if (aaudioEnabled.get() && !aaudioBlockedByParams()) return Mode.AAUDIO;
        return floatEnabled.get() && !precisionFallback ? Mode.FLOAT : Mode.DEFAULT;
    }

    @Override
    public void clearFloatFallback() {
        precisionFallback = false;
    }

    /** Called from the app thread; the actual swap runs on the playback thread. */
    @Override
    public void requestModeChange() {
        requestModeChange(false);
    }

    @Override
    public void requestModeChange(boolean force) {
        if (released) return;
        final ExoPlayer player = playerSupplier.get();
        if (player == null) return;
        final boolean forceSwap = force;
        try {
            player.createMessage((messageType, payload) -> applyPendingMode(forceSwap)).send();
        } catch (RuntimeException e) {
            // Player released between the check and the send, or wrong thread.
            Log.w(TAG, "Could not schedule audio output mode change", e);
        }
    }

    /**
     * Rebuilds the inner sink and waits (bounded) for the playback thread to
     * finish. Mirrors {@link #requestModeChange(boolean)} but blocks the caller
     * until the swap is applied, which is what a paused policy transition
     * needs: play() must not be able to overtake the rebuild. Returns false when
     * there is no configured stream, the player is gone, or the wait timed out.
     */
    @Override
    public boolean reconfigureNow(long timeoutMs) {
        if (released || format == null || currentInner == null) {
            return false;
        }
        final ExoPlayer player = playerSupplier.get();
        if (player == null) {
            return reconfigureOnPlaybackThread();
        }
        final java.util.concurrent.CountDownLatch done =
                new java.util.concurrent.CountDownLatch(1);
        try {
            player.createMessage((messageType, payload) -> {
                try {
                    reconfigureOnPlaybackThread();
                } finally {
                    done.countDown();
                }
            }).send();
            return done.await(timeoutMs, java.util.concurrent.TimeUnit.MILLISECONDS);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return false;
        } catch (RuntimeException e) {
            return false;
        }
    }

    @Override
    public void reconfigureAsync(java.util.function.Consumer<Boolean> onComplete) {
        if (released || format == null || currentInner == null) {
            onComplete.accept(false);
            return;
        }
        final ExoPlayer player = playerSupplier.get();
        if (player == null) {
            boolean applied = reconfigureOnPlaybackThread();
            onComplete.accept(applied);
            return;
        }
        try {
            player.createMessage((messageType, payload) -> {
                boolean applied = false;
                try {
                    applied = reconfigureOnPlaybackThread();
                } finally {
                    onComplete.accept(applied);
                }
            }).send();
        } catch (RuntimeException e) {
            Log.w(TAG, "Could not schedule async audio sink reconfigure", e);
            onComplete.accept(false);
        }
    }

    private boolean reconfigureOnPlaybackThread() {
        if (released || format == null || currentInner == null) return false;
        // When paused with a partially-written buffer staged, flush the old
        // inner first so applyPendingMode(true) runs immediately instead of
        // silently deferring until after play() resumes on the stale sink.
        if (!playWhenReady && hasStagedInput() && inner != null) {
            inner.flush();
        }
        applyPendingMode(true);
        return true;
    }

    static boolean isLowPowerIntegerPcmEligible(@Nullable Format inputFormat, Mode requested) {
        if (inputFormat == null || requested == Mode.AAUDIO) return false;
        return inputFormat.pcmEncoding == C.ENCODING_PCM_16BIT
                || (inputFormat.pcmEncoding == C.ENCODING_PCM_24BIT && requested == Mode.FLOAT);
    }

    private boolean shouldSkipDspProcessor(@Nullable Format inputFormat, Mode requested) {
        final Inner current = currentInner;
        final NativeDspAudioProcessor proc = current != null && current.processor != null
                ? current.processor
                : continuousState;
        return lowPowerRouteEnabled.get()
                && !PulsrOutputRouting.isDspActive()
                && !PulsrOutputRouting.isBitPerfectRequested()
                && (proc == null || !proc.isUsbExclusiveActive())
                && isLowPowerIntegerPcmEligible(inputFormat, requested);
    }

    /** Runs on the playback thread; also directly callable from unit tests. */
    void applyPendingMode(boolean force) {
        if (!aaudioEnabled.get()) {
            aaudioSuspendedByParams = false;
        }
        if (released || format == null || currentInner == null) return;
        if (hasStagedInput()) {
            pendingModeRequested = true;
            pendingForce |= force;
            return;
        }
        final Mode desired = desiredMode();
        Mode effectiveDesired = desired;
        if (effectiveDesired == Mode.AAUDIO && !aaudioSupportsFormatDirectly(format)) {
            effectiveDesired = (floatEnabled.get() && !precisionFallback) ? Mode.FLOAT : Mode.DEFAULT;
        }
        final boolean wantLowPowerSkip = shouldSkipDspProcessor(format, effectiveDesired);
        if (force || effectiveDesired != mode || wantLowPowerSkip != currentInnerSkippedForLowPower) {
            try {
                swapTo(effectiveDesired, true, true);
            } catch (ConfigurationException | RuntimeException e) {
                // A message target must never throw into the playback thread.
                notifySinkError(e);
            }
        }
    }

    private void processPendingModeIfReady() {
        if (pendingModeRequested && !hasStagedInput()) {
            boolean force = pendingForce;
            pendingModeRequested = false;
            pendingForce = false;
            applyPendingMode(force);
        }
    }

    // ---- AudioSink ----

    @Override
    public void setListener(Listener listener) {
        this.listener = listener;
        if (inner != null) inner.setListener(listener);
    }

    @Override
    public void setPlayerId(@Nullable PlayerId playerId) {
        this.playerId = playerId;
        if (inner != null) inner.setPlayerId(playerId);
    }

    @Override
    public void setClock(Clock clock) {
        this.clock = clock;
        if (inner != null) inner.setClock(clock);
    }

    @Override
    public boolean supportsFormat(Format format) {
        return getFormatSupport(format) != SINK_FORMAT_UNSUPPORTED;
    }

    @Override
    public int getFormatSupport(Format format) {
        // VERIFY: on a device with a 24-bit FLAC that the decoder output stays 24-bit/float over AAudio.
        final int support;
        if (!MimeTypes.AUDIO_RAW.equals(format.sampleMimeType)
                || !Util.isEncodingLinearPcm(format.pcmEncoding)) {
            support = SINK_FORMAT_UNSUPPORTED;
        } else if (aaudioSupportsFormatDirectly(format)) {
            support = SINK_FORMAT_SUPPORTED_DIRECTLY;
        } else if (format.pcmEncoding == C.ENCODING_PCM_16BIT) {
            support = SINK_FORMAT_SUPPORTED_DIRECTLY;
        } else if (format.pcmEncoding == C.ENCODING_PCM_FLOAT) {
            support = (floatEnabled.get() && !precisionFallback) || aaudioEnabled.get()
                    ? SINK_FORMAT_SUPPORTED_DIRECTLY
                    : SINK_FORMAT_SUPPORTED_WITH_TRANSCODING;
        } else {
            support = SINK_FORMAT_SUPPORTED_WITH_TRANSCODING;
        }
        if (support != lastReportedFormatSupport) {
            lastReportedFormatSupport = support;
            Log.i(TAG, "getFormatSupport(mode=" + desiredMode()
                    + ", enc=" + format.pcmEncoding
                    + ", rate=" + format.sampleRate
                    + ", ch=" + format.channelCount
                    + ") -> " + support);
        }
        return support;
    }

    /**
     * Whether the AAudio inner sink can carry this format directly, mirroring
     * {@link AAudioAudioSink#getFormatSupport(Format)} so a format the inner
     * sink would refuse is never advertised as directly supported: it falls
     * through to the AudioTrack table instead, which is the sink that takes
     * over after the AAudio fallback.
     *
     * <p>24-bit packed PCM is API 31+ only, and 32-bit needs API 31+ plus
     * exclusive mode; above two channels the AAudio sink is never offered.
     */
    private boolean aaudioSupportsFormatDirectly(Format format) {
        if (desiredMode() != Mode.AAUDIO) return false;
        if (format.sampleRate <= 0) return false;
        if (format.channelCount < 1 || format.channelCount > 2) return false;
        switch (format.pcmEncoding) {
            case C.ENCODING_PCM_16BIT:
            case C.ENCODING_PCM_FLOAT:
                return true;
            case C.ENCODING_PCM_24BIT:
                // AAUDIO_FORMAT_PCM_I24_PACKED does not exist before API 31.
                return AAudioAudioSink.deviceApiLevel() >= 31;
            case C.ENCODING_PCM_32BIT:
                return AAudioAudioSink.deviceApiLevel() >= 31 && preferExclusive.get();
            default:
                return false;
        }
    }

    @Override
    public AudioOffloadSupport getFormatOffloadSupport(Format format) {
        if (inner != null) return inner.getFormatOffloadSupport(format);
        return AudioOffloadSupport.DEFAULT_UNSUPPORTED;
    }

    @Override
    public long getCurrentPositionUs(boolean sourceEnded) {
        if (inner == null) return CURRENT_POSITION_NOT_SET;
        return inner.getCurrentPositionUs(sourceEnded);
    }

    @Override
    @SuppressWarnings("deprecation")
    public void configure(AudioSinkConfig config) throws ConfigurationException {
        if (released) throw new IllegalStateException("PulsrAudioSink released");
        final Format inputFormat = config.format;
        final int specifiedBufferSize = config.preferredBufferSizeOverride;
        final int[] outputChannels = config.outputChannelMapping == null
                ? null
                : config.outputChannelMapping.toArray();
        this.lastConfig = config;
        this.format = inputFormat;
        decodedPcm = new int[] {inputFormat.pcmEncoding, inputFormat.sampleRate, inputFormat.channelCount};
        PulsrOutputRouting.observeDecoded(this, playerSupplier.get());
        this.bufferSize = specifiedBufferSize;
        this.outputChannels = outputChannels == null ? null : outputChannels.clone();
        this.endOfStreamQueued = false;
        // The mode is chosen per stream, not only per preference: a format the
        // AAudio inner sink cannot carry (more than two channels, or 24-bit
        // below API 31) must fall back to the AudioTrack backends here instead
        // of entering AAUDIO, failing configure() and taking the session's
        // AAudio preference down with it. getFormatSupport() already reports
        // such a format through the AudioTrack table; this keeps the actual
        // configure consistent with that answer.
        Mode desired = desiredMode();
        if (desired == Mode.AAUDIO && !aaudioSupportsFormatDirectly(inputFormat)) {
            desired = (floatEnabled.get() && !precisionFallback) ? Mode.FLOAT : Mode.DEFAULT;
        }
        final boolean wantLowPowerSkip = shouldSkipDspProcessor(inputFormat, desired);
        // Only tear down on track boundary when a processor is required (e.g.
        // 16-bit -> 24-bit in DEFAULT). Keep an already-live processor across
        // 24-bit -> 16-bit transitions; explicit policy toggles use force=true.
        final boolean mustAttachProcessor =
                currentInnerSkippedForLowPower && !wantLowPowerSkip;
        if (currentInner == null || mode != desired || mustAttachProcessor) {
            swapTo(desired, false, false);
        } else {
            inner.configure(config);
        }
    }

    @Override
    public void play() {
        playWhenReady = true;
        if (inner != null) inner.play();
    }

    @Override
    public void handleDiscontinuity() {
        if (inner != null) inner.handleDiscontinuity();
    }

    @Override
    public boolean handleBuffer(ByteBuffer buffer, long presentationTimeUs,
            int encodedAccessUnitCount) throws InitializationException, WriteException {
        final AudioSink activeInner = inner;
        if (activeInner == null) {
            final Format fmt = format != null ? format : new Format.Builder().build();
            throw new InitializationException(
                    "configure() has not been called", 0, fmt, false, null);
        }
        pushBitPerfectStateToAaudio();
        try {
            boolean consumed = activeInner.handleBuffer(buffer, presentationTimeUs, encodedAccessUnitCount);
            processPendingModeIfReady();
            return consumed;
        } catch (NativeDspAudioProcessor.TapSrcException e) {
            // No source or editor state was committed. Reconfigure at source
            // rate; never send wrong-rate passthrough bytes into the old track.
            tapSrcFailed = true;
            if (fallbackListener != null) fallbackListener.onTapSrcFailed(e);
            notifySinkError(e);
            try {
                swapTo(mode, false, true);
            } catch (ConfigurationException failure) {
                throw new InitializationException("Source-rate fallback configuration failed", 0,
                        format, false, failure);
            }
            final AudioSink retryInner = inner;
            if (retryInner == null) {
                throw new InitializationException("Source-rate fallback sink unavailable", 0,
                        format, false, e);
            }
            return retryInner.handleBuffer(buffer, presentationTimeUs, encodedAccessUnitCount);
        } catch (WriteException | InitializationException e) {
            if (mode == Mode.AAUDIO) {
                if (fallbackFromAaudio(e)) {
                    final AudioSink retryInner = inner;
                    if (retryInner == null) throw e;
                    return retryInner.handleBuffer(buffer, presentationTimeUs, encodedAccessUnitCount);
                }
            }
            if (mode == Mode.FLOAT) {
                precisionFallback = true;
                notifyFloatRejected(e instanceof InitializationException ? "initialize_failed" : "write_failed", e);
                try {
                    swapTo(Mode.DEFAULT, false, true);
                } catch (ConfigurationException failure) {
                    notifySinkError(failure);
                    throw e;
                }
                final AudioSink retryInner = inner;
                if (retryInner == null) throw e;
                return retryInner.handleBuffer(buffer, presentationTimeUs, encodedAccessUnitCount);
            }
            throw e;
        }
    }

    @Override
    public void playToEndOfStream() throws WriteException {
        endOfStreamQueued = true;
        if (inner != null) inner.playToEndOfStream();
        processPendingModeIfReady();
    }

    @Override
    public boolean isEnded() {
        return inner != null && inner.isEnded();
    }

    @Override
    public boolean hasPendingData() {
        return inner != null && inner.hasPendingData();
    }

    @Override
    public void setPlaybackParameters(PlaybackParameters playbackParameters) {
        PlaybackParameters resolved = playbackParameters == null
                ? PlaybackParameters.DEFAULT : playbackParameters;
        this.playbackParameters = resolved;
        final AudioSink previousInner = inner;
        if (desiredMode() != mode) {
            applyPendingMode(false);
        }
        if (inner != null && inner == previousInner
                && !(mode == Mode.AAUDIO && !PlaybackParameters.DEFAULT.equals(resolved))) {
            inner.setPlaybackParameters(resolved);
        }
        if (aaudioSuspendedByParams && aaudioBlockedByParams()) {
            lastSuspensionReason = suspensionReasonForParams();
        }
    }

    @Override
    public PlaybackParameters getPlaybackParameters() {
        return inner != null ? inner.getPlaybackParameters() : playbackParameters;
    }

    @Override
    public void setSkipSilenceEnabled(boolean skipSilenceEnabled) {
        this.skipSilenceEnabled = skipSilenceEnabled;
        final AudioSink previousInner = inner;
        if (desiredMode() != mode) {
            applyPendingMode(false);
        }
        if (inner != null && inner == previousInner
                && !(mode == Mode.AAUDIO && skipSilenceEnabled)) {
            inner.setSkipSilenceEnabled(skipSilenceEnabled);
        }
        if (aaudioSuspendedByParams && aaudioBlockedByParams()) {
            lastSuspensionReason = suspensionReasonForParams();
        }
    }

    @Override
    public boolean getSkipSilenceEnabled() {
        return skipSilenceEnabled;
    }

    @Override
    public void setAudioAttributes(AudioAttributes audioAttributes) {
        this.audioAttributes = audioAttributes;
        if (inner != null) inner.setAudioAttributes(audioAttributes);
    }

    @Nullable
    @Override
    public AudioAttributes getAudioAttributes() {
        return audioAttributes;
    }

    @Override
    public void setAudioSessionId(int audioSessionId) {
        this.audioSessionId = audioSessionId;
        if (inner != null) inner.setAudioSessionId(audioSessionId);
    }

    @Override
    public void setAuxEffectInfo(AuxEffectInfo auxEffectInfo) {
        this.auxEffectInfo = auxEffectInfo;
        if (inner != null) inner.setAuxEffectInfo(auxEffectInfo);
    }

    @Override
    public void setPreferredDevice(@Nullable AudioDeviceInfo audioDeviceInfo) {
        this.preferredDevice = audioDeviceInfo;
        if (inner != null) inner.setPreferredDevice(audioDeviceInfo);
    }

    @Override
    public void setOutputStreamOffsetUs(long outputStreamOffsetUs) {
        this.outputStreamOffsetUs = outputStreamOffsetUs;
        if (inner != null) inner.setOutputStreamOffsetUs(outputStreamOffsetUs);
    }

    @Override
    public void setOffloadMode(int offloadMode) {
        this.offloadMode = offloadMode;
        if (inner != null) inner.setOffloadMode(offloadMode);
    }

    @Override
    public void setOffloadDelayPadding(int delayInFrames, int paddingInFrames) {
        this.offloadDelayFrames = delayInFrames;
        this.offloadPaddingFrames = paddingInFrames;
        if (inner != null) inner.setOffloadDelayPadding(delayInFrames, paddingInFrames);
    }

    @Override
    public void enableTunnelingV21() {
        tunnelingEnabled = true;
        if (inner != null) inner.enableTunnelingV21();
    }

    @Override
    public void disableTunneling() {
        tunnelingEnabled = false;
        if (inner != null) inner.disableTunneling();
    }

    @Override
    public long getAudioTrackBufferSizeUs() {
        return inner != null ? inner.getAudioTrackBufferSizeUs() : C.TIME_UNSET;
    }

    @Override
    public void setVolume(float volume) {
        this.volume = volume;
        if (inner != null) inner.setVolume(volume);
    }

    @Override
    public void pause() {
        playWhenReady = false;
        final AudioSink activeInner = inner;
        if (activeInner != null) activeInner.pause();
        final Inner current = currentInner;
        if (current != null && current.processor != null)
            current.processor.releaseUsbProducer();
        processPendingModeIfReady();
    }

    @Override
    public void flush() {
        endOfStreamQueued = false;
        final AudioSink activeInner = inner;
        if (activeInner != null) activeInner.flush();
        // Default mode inserts the processor in the DefaultAudioSink chain, so
        // Media3 flushes it without FloatDspAudioSink's explicit native reset.
        // Clear the DSP history here after the sink flush (whose onFlush may
        // have re-synced the rate) so a seek cannot replay the old position's
        // reverb tail/limiter envelope. Float mode resets inside its own flush.
        final Inner current = currentInner;
        if (mode == Mode.DEFAULT && current != null && current.processor != null) {
            current.processor.resetNativeState();
        }
        processPendingModeIfReady();
    }

    @Override
    public void reset() {
        endOfStreamQueued = false;
        format = null;
        continuousState = null;
        pendingModeRequested = false;
        pendingForce = false;
        tapSrcFailed = false;
        if (fallbackListener != null) fallbackListener.onSinkReset();
        decodedPcm = new int[] {0, 0, 0};
        final Inner current = currentInner;
        if (current != null && current.processor != null)
            current.processor.releaseUsbProducer();
        final AudioSink activeInner = inner;
        if (activeInner != null) activeInner.reset();
    }

    @Override
    public void release() {
        final Inner toRelease;
        synchronized (this) {
            if (released) return;
            released = true;
            format = null;
            pendingModeRequested = false;
            pendingForce = false;
            endOfStreamQueued = false;
            continuousState = null;
            aaudioSuspendedByParams = false;
            decodedPcm = new int[] {0, 0, 0};
            toRelease = currentInner;
            currentInner = null;
            inner = null;
            mode = null;
        }
        PulsrOutputRouting.unobserveDecoded(this);
        if (toRelease != null) {
            releaseInner(toRelease);
        }
        if (processorListener != null) processorListener.onActiveProcessorChanged(null);
    }

    // ---- swap mechanics ----

    /**
     * Mirrors the app-level bit-perfect/DoP request onto the live AAudio sink.
     * The sink caches the pair, so pushing it per buffer is cheap and only an
     * actual change reaches JNI. No-op for the AudioTrack-backed inners.
     */
    private void pushBitPerfectStateToAaudio() {
        final Inner current = currentInner;
        if (current == null || current.nativeSink == null) return;
        current.nativeSink.setBitPerfect(
                PulsrOutputRouting.isBitPerfectRequested(),
                PulsrOutputRouting.isDopRequested());
    }

    private void swapTo(Mode desired, boolean internal, boolean sameStream) throws ConfigurationException {
        final Inner previous = currentInner;
        // Error policy (internal) is independent of stream identity: SRC/write
        // fallbacks must retain trimming even when their errors are propagated.
        final Inner continuing = sameStream ? previous : null;
        if (previous != null && previous.processor != null) continuousState = previous.processor;
        // Two AAudio streams cannot coexist (the native close now drains the
        // queued tail), so leaving AAUDIO still releases first. Entering
        // exclusive AAUDIO no longer does: the replacement is opened while the
        // AudioTrack is still alive, so a refused open cannot drop its queued
        // audio. If that open is refused the old inner is released and the
        // normal candidate chain retries once below.
        final boolean leavingAaudio = (mode == Mode.AAUDIO);
        final boolean enteringAaudioExclusive = (desired == Mode.AAUDIO && preferExclusive.get());
        if (currentInner != null && leavingAaudio) {
            final Inner old = currentInner;
            currentInner = null;
            inner = null;
            mode = null;
            if (processorListener != null) processorListener.onActiveProcessorChanged(null);
            releaseInner(old);
        }
        Mode appliedMode = desired;
        Inner candidate = null;
        if (currentInner != null && enteringAaudioExclusive) {
            candidate = createNextToLiveTrack(appliedMode, continuing);
        }
        Exception lastFailure = null;
        try {
            if (candidate == null) candidate = createConfigured(appliedMode, continuing);
        } catch (ConfigurationException | RuntimeException first) {
            lastFailure = first;
            if (desired == Mode.AAUDIO) {
                // The fallback listener flips the player's AAudio preference;
                // then honour the still-requested float/16-bit mode.
                notifyAaudioRejected("configure_failed", first);
                appliedMode = desiredMode();
                if (appliedMode == Mode.AAUDIO) {
                    appliedMode = floatEnabled.get() ? Mode.FLOAT : Mode.DEFAULT;
                }
            } else if (desired == Mode.FLOAT) {
                // Float is an enhancement; degrade to the historical 16-bit
                // sink instead of failing playback.
                notifyFloatRejected("configure_failed", first);
                appliedMode = Mode.DEFAULT;
            }
            if (appliedMode != desired) {
                try {
                    candidate = createConfigured(appliedMode, continuing);
                } catch (ConfigurationException | RuntimeException second) {
                    lastFailure = second;
                    if (appliedMode == Mode.FLOAT) {
                        notifyFloatRejected("configure_failed", second);
                        appliedMode = Mode.DEFAULT;
                        try {
                            candidate = createConfigured(appliedMode, continuing);
                        } catch (ConfigurationException | RuntimeException third) {
                            lastFailure = third;
                        }
                    }
                }
            }
        }
        if (candidate == null && internal && currentInner == null) {
            try {
                candidate = createConfigured(Mode.DEFAULT, null);
                appliedMode = Mode.DEFAULT;
            } catch (ConfigurationException | RuntimeException lastResortFailure) {
                lastFailure = lastResortFailure;
            }
        }
        if (candidate == null) {
            failSwap(lastFailure, internal);
            return;
        }

        final Inner old = currentInner;
        if (sameStream && previous != null && candidate.sink instanceof FloatDspAudioSink) {
            // Continue only the unaccepted tail; carry gapless state across modes.
            if (previous.sink instanceof FloatDspAudioSink)
                ((FloatDspAudioSink) previous.sink).transferPendingTo((FloatDspAudioSink) candidate.sink);
            else if (previous.nativeSink != null)
                previous.nativeSink.transferPendingTo((FloatDspAudioSink) candidate.sink);
        } else if (sameStream && previous != null && candidate.nativeSink != null) {
            if (previous.sink instanceof FloatDspAudioSink)
                candidate.nativeSink.adoptFrameEditor(((FloatDspAudioSink) previous.sink).frameEditor());
            else if (previous.nativeSink != null)
                candidate.nativeSink.adoptFrameEditor(previous.nativeSink.frameEditor());
        }
        currentInner = candidate;
        inner = candidate.sink;
        mode = appliedMode;
        currentInnerSkippedForLowPower = candidate.lowPowerBypassed;
        if (processorListener != null) {
            processorListener.onActiveProcessorChanged(
                    appliedMode == Mode.AAUDIO ? null : candidate.processor);
        }
        if (tapSrcFailed && candidate.processor != null) candidate.processor.setTapSrcTargetRate(0);
        if (old != null) releaseInner(old);
        updateAaudioSuspensionNotification(appliedMode);
        pushBitPerfectStateToAaudio();

        if (playWhenReady) inner.play();
        if (endOfStreamQueued) {
            try {
                inner.playToEndOfStream();
            } catch (WriteException e) {
                notifySinkError(e);
            }
        }
    }

    /**
     * Opens the exclusive AAudio replacement while the previous AudioTrack sink
     * is still alive, so a refused open cannot drop its queued audio. Returns
     * null after releasing the old inner; the caller then retries the normal
     * candidate chain once, and that retry owns the rejection reporting.
     */
    @Nullable
    private Inner createNextToLiveTrack(Mode desired, @Nullable Inner continuing) {
        try {
            return createConfigured(desired, continuing);
        } catch (ConfigurationException | RuntimeException refusedNextToOld) {
            final Inner old = currentInner;
            currentInner = null;
            inner = null;
            mode = null;
            if (processorListener != null) processorListener.onActiveProcessorChanged(null);
            releaseInner(old);
            return null;
        }
    }

    private Inner createConfigured(Mode mode, @Nullable Inner previous) throws ConfigurationException {
        Inner candidate = createInner(mode);
        try {
            applyState(candidate.sink);
            if (continuousState != null && candidate.processor != null)
                continuousState.copyContinuousStateTo(candidate.processor);
            // Listener owns the current device target. Install it BEFORE final
            // configure/flush latches the output rate, including first playback.
            if (processorListener != null) processorListener.onActiveProcessorChanged(candidate.processor);
            if (tapSrcFailed && candidate.processor != null) candidate.processor.setTapSrcTargetRate(0);
            if (previous != null && previous.sink instanceof FloatDspAudioSink
                    && ((FloatDspAudioSink) previous.sink).hasStagedInput()
                    && candidate.sink instanceof FloatDspAudioSink) {
                ((FloatDspAudioSink) previous.sink).configurePendingReplacement(
                        (FloatDspAudioSink) candidate.sink);
            } else {
                candidate.sink.configure(lastConfig != null
                        ? lastConfig
                        : new AudioSinkConfig.Builder(format).build());
            }
            return candidate;
        } catch (ConfigurationException | RuntimeException failure) {
            if (processorListener != null) processorListener.onActiveProcessorChanged(
                    currentInner == null ? null : currentInner.processor);
            releaseInner(candidate);
            throw failure;
        }
    }

    private void failSwap(Exception failure, boolean internal)
            throws ConfigurationException {
        if (internal) {
            notifySinkError(failure);
            return;
        }
        if (failure instanceof ConfigurationException) {
            throw (ConfigurationException) failure;
        }
        throw new ConfigurationException(failure, format);
    }

    private boolean fallbackFromAaudio(Exception cause) {
        notifyAaudioRejected("write_failed", cause);
        if (desiredMode() == Mode.AAUDIO) {
            // The player did not flip its preference (e.g. listener unavailable);
            // avoid an infinite AAudio retry loop.
            return false;
        }
        try {
            swapTo(desiredMode(), true, true);
        } catch (ConfigurationException e) {
            notifySinkError(e);
            return false;
        }
        return inner != null;
    }

    private void updateAaudioSuspensionNotification(Mode appliedMode) {
        if (!aaudioEnabled.get()) {
            aaudioSuspendedByParams = false;
            return;
        }
        if (aaudioBlockedByParams() && appliedMode != Mode.AAUDIO) {
            final String reason = suspensionReasonForParams();
            lastSuspensionReason = reason;
            if (!aaudioSuspendedByParams) {
                aaudioSuspendedByParams = true;
                if (fallbackListener != null) {
                    fallbackListener.onAaudioSuspended(reason, true);
                }
            }
        } else if (aaudioSuspendedByParams && appliedMode == Mode.AAUDIO) {
            aaudioSuspendedByParams = false;
            if (fallbackListener != null) {
                fallbackListener.onAaudioSuspended(lastSuspensionReason, false);
            }
        }
    }

    private void notifyAaudioRejected(String reason, Exception cause) {
        Log.w(TAG, "AAudio output rejected (" + reason + "); falling back", cause);
        if (fallbackListener != null) {
            fallbackListener.onAaudioRejected(reason, cause);
        }
    }

    private void notifyFloatRejected(String reason, Exception cause) {
        precisionFallback = true;
        Log.w(TAG, "Float output rejected (" + reason + "); using dithered PCM16 (not bit-perfect)", cause);
        if (fallbackListener != null) {
            fallbackListener.onFloatRejected(reason, cause);
        }
    }

    private void notifySinkError(Exception e) {
        if (listener != null) listener.onAudioSinkError(e);
    }

    private void applyState(AudioSink sink) {
        if (listener != null) sink.setListener(listener);
        if (playerId != null) sink.setPlayerId(playerId);
        if (clock != null) sink.setClock(clock);
        if (audioAttributes != null) sink.setAudioAttributes(audioAttributes);
        if (audioSessionId != C.AUDIO_SESSION_ID_UNSET) sink.setAudioSessionId(audioSessionId);
        if (auxEffectInfo != null) sink.setAuxEffectInfo(auxEffectInfo);
        if (playbackParameters != null) sink.setPlaybackParameters(playbackParameters);
        sink.setSkipSilenceEnabled(skipSilenceEnabled);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && preferredDevice != null) {
            sink.setPreferredDevice(preferredDevice);
        }
        sink.setVolume(volume);
        if (outputStreamOffsetUs != C.TIME_UNSET) {
            sink.setOutputStreamOffsetUs(outputStreamOffsetUs);
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            sink.setOffloadMode(offloadMode);
            sink.setOffloadDelayPadding(offloadDelayFrames, offloadPaddingFrames);
        }
        if (tunnelingEnabled) sink.enableTunnelingV21();
    }

    @SuppressWarnings("deprecation")
    private Inner createInner(Mode requested) {
        if (innerFactory != null) {
            return innerFactory.create(requested == Mode.AAUDIO, requested == Mode.FLOAT);
        }
        if (requested == Mode.AAUDIO) {
            AAudioAudioSink nativeSink = new AAudioAudioSink(
                    preferExclusive.get(), targetBufferMs.get());
            PulsrOutputRouting.observe(nativeSink);
            return new Inner(nativeSink, null, nativeSink, null);
        }
        // True low-power bit-perfect route: skip instantiating NativeDspAudioProcessor
        // (and its native AudioDspEngine) completely for eligible integer PCM.
        final boolean skipDspProcessor = shouldSkipDspProcessor(format, requested);
        final NativeDspAudioProcessor processor;
        if (skipDspProcessor) {
            processor = null;
        } else {
            // Own the high-resolution path even for DEFAULT: Media3's stock
            // converter discards PCM24/32 low bytes before custom DSP can see them.
            processor = new NativeDspAudioProcessor();
            processor.setFloatOutput(true);
        }
        // Scale Media3 AudioTrack PCM buffer durations from the requested
        // targetBufferMs so high-bitrate Bluetooth codecs (LDAC 990 / aptX
        // Lossless / LHDC) and hi-res PCM streams avoid buffer underruns.
        // Pass the buffer-size provider to AudioTrackAudioOutputProvider because
        // Media3's DefaultAudioSink.Builder forbids setting both
        // audioOutputProvider and audioTrackBufferSizeProvider together.
        DefaultAudioSink defaultSink = null;
        try {
            int requestedMs = targetBufferMs.get();
            int minPcmBufferUs = requestedMs > 0 ? Math.max(250_000, requestedMs * 1_000) : 250_000;
            int maxPcmBufferUs = Math.max(750_000, minPcmBufferUs * 2);
            DefaultAudioTrackBufferSizeProvider bufferSizeProvider =
                    new DefaultAudioTrackBufferSizeProvider.Builder()
                            .setMinPcmBufferDurationUs(minPcmBufferUs)
                            .setMaxPcmBufferDurationUs(maxPcmBufferUs)
                            .build();
            PulsrOutputRouting.CapturingAudioOutputProvider outputProvider =
                    PulsrOutputRouting.createCapturingOutputProvider(context, bufferSizeProvider);
            defaultSink = new DefaultAudioSink.Builder(context)
                    .setAudioOutputProvider(outputProvider)
                    .setEnableFloatOutput(requested == Mode.FLOAT)
                    .setEnableAudioTrackPlaybackParams(enableAudioTrackPlaybackParams)
                    .setAudioProcessors(new androidx.media3.common.audio.AudioProcessor[0])
                    .build();
            PulsrOutputRouting.observe(defaultSink, outputProvider);
            AudioSink outer = new FloatDspAudioSink(
                    defaultSink, processor, true, requested == Mode.DEFAULT, true, skipDspProcessor);
            return new Inner(outer, defaultSink, null, processor, skipDspProcessor);
        } catch (RuntimeException failure) {
            if (defaultSink != null) {
                PulsrOutputRouting.unobserve(defaultSink);
                try {
                    defaultSink.release();
                } catch (RuntimeException ignored) {}
            }
            if (processor != null) {
                try {
                    processor.release();
                } catch (RuntimeException ignored) {}
            }
            throw failure;
        }
    }

    private void releaseInner(Inner holder) {
        if (holder.nativeSink != null) PulsrOutputRouting.unobserve(holder.nativeSink);
        if (holder.defaultSink != null) PulsrOutputRouting.unobserve(holder.defaultSink);
        try {
            holder.sink.release();
        } catch (RuntimeException e) {
            Log.w(TAG, "Inner sink release failed: " + e.getMessage());
        }
        if (holder.processor != null) {
            try {
                holder.processor.release();
            } catch (RuntimeException e) {
                Log.w(TAG, "Processor release failed: " + e.getMessage());
            }
        }
    }
}
