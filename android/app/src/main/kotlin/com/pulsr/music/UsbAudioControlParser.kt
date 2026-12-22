package com.pulsr.music

/**
 * Pure parser for USB Audio Class (UAC1/UAC2/UAC3) Audio Control
 * class-specific descriptors.
 *
 * From a raw configuration descriptor stream it extracts:
 *  - the advertised UAC version (from the Audio Control interface protocol),
 *  - the Feature Unit that carries a Volume control **on the playback path**
 *    (needed to issue GET/SET_CUR volume class requests),
 *  - the AudioStreaming interface that owns an isochronous OUT endpoint
 *    (a capture-only interface must never become the playback target),
 *  - the Clock Source that actually feeds that streaming interface, resolved
 *    through the terminal / clock-selector topology instead of by descriptor
 *    order.
 *
 * Framework-free and bounds-checked so it can be unit tested on the JVM and can
 * never throw on a malformed/truncated descriptor blob.
 */

/**
 * Rates probed inside a *continuous* (`bSamFreqType == 0`, or a UAC2 Clock
 * Source subrange with `wMIN != wMAX`) advertised range, and used to summarise
 * a UAC2 Clock-Source range.
 *
 * A continuous range is the device's "anything in between" claim, so the exact
 * set is unknowable without a rate-by-rate probe. These are the rates audio
 * hardware actually locks to, up to 768 kHz so 705.6/768 kHz PCM (DSD256/512
 * class material) is not silently dropped from the advertised capability.
 */
private val STANDARD_SAMPLE_RATES = intArrayOf(
    44100, 48000, 88200, 96000, 176400, 192000, 352800, 384000, 705600, 768000,
)

object UsbAudioControlParser {
    /** Lowest plausible audio rate a descriptor may advertise. */
    private const val MIN_PLAUSIBLE_RATE = 8_000

    /** Highest plausible audio rate a descriptor may advertise. */
    private const val MAX_PLAUSIBLE_RATE = 1_536_000


    const val UAC_NONE = 0
    const val UAC1 = 1
    const val UAC2 = 2
    const val UAC3 = 3

    data class FeatureUnitVolume(
        val unitId: Int,
        /** Audio Control interface number (wIndex low byte for class requests). */
        val interfaceNumber: Int,
        val channels: Int,
        val volumeOnMaster: Boolean,
        val writableChannels: List<Int> = if (volumeOnMaster) listOf(0) else emptyList(),
        val muteOnMaster: Boolean = false,
        val writableMuteChannels: List<Int> =
            if (muteOnMaster) listOf(0) else emptyList(),
    ) {
        val controlChannels: List<Int> get() = when {
            0 in writableChannels -> listOf(0)
            channels > 0 && (1..channels).all { it in writableChannels } -> (1..channels).toList()
            else -> emptyList()
        }

        val controlMuteChannels: List<Int> get() = when {
            0 in writableMuteChannels -> listOf(0)
            channels > 0 && (1..channels).all { it in writableMuteChannels } ->
                (1..channels).toList()
            else -> emptyList()
        }

        val hasMuteControl: Boolean get() = controlMuteChannels.isNotEmpty()
    }

    /** The AudioStreaming isochronous OUT endpoint used for exclusive playback. */
    data class StreamingEndpoint(
        val address: Int,
        val interfaceNumber: Int,
        val altSetting: Int,
        val maxPacketSize: Int,
    )

    /**
     * A UAC2 Clock Source entity. Needed to issue the Clock-Source
     * `SET_CUR(CS_SAM_FREQ_CONTROL)` request that actually programs the DAC's
     * sample clock before streaming (UAC1 has no clock entity; its rate is set
     * on the streaming endpoint instead).
     *
     * When a device has several Clock Sources, [Result.clockSource] is the one
     * the playback stream is wired to (terminal -> clock, through a Clock
     * Selector when the device uses one), not simply the first entity in the
     * descriptor list.
     */
    data class ClockSource(
        /** bClockID of the Clock Source entity (wIndex high byte of the request). */
        val clockId: Int,
        /** AudioControl interface number (wIndex low byte of the request). */
        val controlInterface: Int,
        /**
         * True when the Clock Frequency Control is host read/write (bmControls
         * D1..D0 == 0b11). When it is read-only (0b01) the clock exposes a
         * single fixed rate and SET_CUR must NOT be issued.
         */
        val frequencyProgrammable: Boolean,
        /**
         * True when Clock Validity Control (bmControls D3..D2) is host readable
         * (read-only 0b01 or read/write 0b11), i.e. the device answers
         * `GET_CUR(CS_CLOCK_VALID_CONTROL)` for this clock. When it is not
         * readable the clock cannot be asked and must be assumed valid.
         */
        val validityReadable: Boolean = false,
    )

    /**
     * One AudioStreaming alternate setting's FORMAT_TYPE_I wire format. Lets the
     * caller SELECT the alt setting whose subslot size / bit resolution matches
     * the requested bit depth instead of blindly using the first iso-OUT
     * endpoint.
     */
    data class AltSettingFormat(
        val interfaceNumber: Int,
        val altSetting: Int,
        /** Isochronous OUT endpoint address exposed by this alt setting. */
        val endpointAddress: Int,
        val maxPacketSize: Int,
        /** Bytes per audio subslot on the wire: UAC2 bSubslotSize / UAC1 bSubframeSize. */
        val subslotSize: Int,
        /** Valid bits per sample: bBitResolution. */
        val bitResolution: Int,
        /** bNrChannels where advertised (UAC1 FORMAT_TYPE_I / UAC2 AS_GENERAL), else 0. */
        val channels: Int,
        /** Async feedback IN endpoint address on this alt setting, if any. */
        val feedbackEndpointAddress: Int?,
        /** Discrete/continuous rates declared by this alt (UAC1); empty for UAC2. */
        val supportedRates: List<Int>,
        /**
         * True when the UAC1 CS_ENDPOINT descriptor (0x25, EP_GENERAL) declares
         * Sampling Frequency control support (bmAttributes bit 0 == 1), or when
         * no CS_ENDPOINT descriptor was present (legacy default).
         */
        val sampleRateControlSupported: Boolean = true,
    )

    data class Result(
        val uacVersion: Int,
        val volumeUnit: FeatureUnitVolume?,
        val streamingInterface: Int?,
        val streamingEndpoint: StreamingEndpoint? = null,
        val feedbackEndpoint: StreamingEndpoint? = null,
        val supportedRates: List<Int> = emptyList(),
        val clockSource: ClockSource? = null,
        val altSettingFormats: List<AltSettingFormat> = emptyList(),
        /** Every Clock Source entity found, in descriptor order. */
        val clockSources: List<ClockSource> = emptyList(),
        /** AudioControl interface number (wIndex low byte), or -1 when absent. */
        val controlInterface: Int = -1,
        /** bTerminalLink of the playback AudioStreaming interface, if any. */
        val playbackTerminalId: Int? = null,
        /** Terminal ID -> bCSourceID (UAC2 clock entity wired to a terminal). */
        val terminalClockIds: Map<Int, Int> = emptyMap(),
        /** Clock Selector ID -> its input clock entity IDs, in pin order. */
        val clockSelectorInputs: Map<Int, List<Int>> = emptyMap(),
        /** Clock Multiplier ID -> the clock entity ID it multiplies. */
        val clockMultiplierSources: Map<Int, Int> = emptyMap(),
        /**
         * Clock Selector ID -> the AudioControl interface number that owns it.
         * `CX_CLOCK_SELECTOR_CONTROL` has to address that interface in wIndex,
         * which is not necessarily `controlInterface` on multi-AC devices.
         */
        val clockSelectorInterfaces: Map<Int, Int> = emptyMap(),
    ) {
        val hasVolumeControl: Boolean get() = volumeUnit?.controlChannels?.isNotEmpty() == true
        val hasMuteControl: Boolean get() = volumeUnit?.hasMuteControl == true
        val hasFeedbackEndpoint: Boolean get() = feedbackEndpoint != null
    }

    private const val DESC_INTERFACE = 0x04
    private const val DESC_ENDPOINT = 0x05
    private const val DESC_CS_INTERFACE = 0x24
    private const val DESC_CS_ENDPOINT = 0x25

    private const val CLASS_AUDIO = 0x01
    private const val CLASS_VENDOR_SPECIFIC = 0xFF
    private const val SUBCLASS_AUDIOCONTROL = 0x01
    private const val SUBCLASS_AUDIOSTREAMING = 0x02

    private const val SUBTYPE_FEATURE_UNIT = 0x06

    // AudioControl entity subtypes (UAC1 and UAC2 share the numbering for
    // units/terminals; the clock entities only exist from UAC2 on).
    private const val SUBTYPE_INPUT_TERMINAL = 0x02
    private const val SUBTYPE_OUTPUT_TERMINAL = 0x03
    private const val SUBTYPE_SELECTOR_UNIT = 0x05

    /**
     * UAC2 Audio Control CLOCK_SOURCE class-specific subtype: 0x0A, matching
     * the Audio Class 2 definition (kernel `UAC2_CLOCK_SOURCE`). 0x0B is
     * CLOCK_SELECTOR, whose own clock ID is only an alias for one of the
     * Clock Sources connected to its inputs.
     */
    private const val SUBTYPE_CLOCK_SOURCE = 0x0A
    private const val SUBTYPE_CLOCK_SELECTOR = 0x0B

    /**
     * UAC2 CLOCK_MULTIPLIER (4.7.2.13): bClockID, bSourceID. Like a selector it
     * is an alias — the programmable clock is the source it multiplies.
     */
    private const val SUBTYPE_CLOCK_MULTIPLIER = 0x0C

    /** AudioStreaming class-specific subtypes / format identifiers. */
    private const val SUBTYPE_AS_GENERAL = 0x01
    private const val SUBTYPE_FORMAT_TYPE = 0x02
    private const val FORMAT_TYPE_I = 0x01
    private const val FORMAT_TYPE_III = 0x03

    /** Clock Source bmControls D1..D0 (Clock Frequency Control); 0b11 == read/write. */
    private const val CLOCK_FREQ_CONTROL_MASK = 0x03
    private const val CLOCK_FREQ_CONTROL_RW = 0x03

    /** Clock Source bmControls D3..D2 (Clock Validity Control). */
    private const val CLOCK_VALIDITY_SHIFT = 2
    private const val CLOCK_VALIDITY_MASK = 0x03

    /** UAC1 Feature Unit control bitmap: D0 Mute, D1 Volume (1 = RW). */
    private const val CONTROL_MUTE = 0x01
    private const val CONTROL_VOLUME = 0x02

    /** Guard against a descriptor that points an entity back at itself. */
    private const val MAX_ENTITY_HOPS = 64

    /** Standard interface descriptor offsets. */
    private const val OFF_IF_CLASS = 5
    private const val OFF_IF_SUBCLASS = 6
    private const val OFF_IF_PROTOCOL = 7
    private const val OFF_IF_NUMBER = 2
    private const val OFF_IF_ALT = 3

    /** Standard endpoint descriptor offsets + isochronous transfer type. */
    private const val OFF_EP_ADDRESS = 2
    private const val OFF_EP_ATTRIBUTES = 3
    private const val OFF_EP_MAX_PACKET = 4
    private const val XFER_ISOCHRONOUS = 0x01
    private const val EP_DIR_IN = 0x80

    /**
     * True when the interface's class/subclass/protocol triple really describes
     * a USB Audio Class streaming (0x02) or control (0x01) interface.
     *
     * A vendor-specific (0xFF) class only counts when the subclass and protocol
     * also look like audio: several non-audio accessories (ADB among them)
     * publish class 0xFF, and accepting any of them as "a DAC" made the app
     * open the wrong device.
     */
    fun isAudioFunctionInterface(
        ifaceClass: Int,
        ifaceSubclass: Int,
        ifaceProtocol: Int,
        allowVendor: Boolean = true,
    ): Boolean =
        (ifaceSubclass == SUBCLASS_AUDIOCONTROL || ifaceSubclass == SUBCLASS_AUDIOSTREAMING) &&
            (ifaceClass == CLASS_AUDIO || (allowVendor && looksLikeVendorAudio(ifaceClass, ifaceProtocol)))

    fun isAudioStreamingInterface(
        ifaceClass: Int,
        ifaceSubclass: Int,
        ifaceProtocol: Int,
        allowVendor: Boolean = true,
    ): Boolean = ifaceSubclass == SUBCLASS_AUDIOSTREAMING &&
        (ifaceClass == CLASS_AUDIO || (allowVendor && looksLikeVendorAudio(ifaceClass, ifaceProtocol)))

    fun isAudioControlInterface(
        ifaceClass: Int,
        ifaceSubclass: Int,
        ifaceProtocol: Int,
        allowVendor: Boolean = true,
    ): Boolean = ifaceSubclass == SUBCLASS_AUDIOCONTROL &&
        (ifaceClass == CLASS_AUDIO || (allowVendor && looksLikeVendorAudio(ifaceClass, ifaceProtocol)))

    /**
     * Vendor-specific interfaces are audio only when the protocol agrees: the
     * subclass alone (0x01/0x02) is shared with CDC and other classes, and
     * class 0xFF alone is shared with ADB and other accessories.
     */
    private fun looksLikeVendorAudio(ifaceClass: Int, ifaceProtocol: Int): Boolean =
        ifaceClass == CLASS_VENDOR_SPECIFIC &&
            (ifaceProtocol == 0x00 || ifaceProtocol == 0x20)

    /**
     * A vendor-specific (0xFF) configuration only qualifies for audio parsing
     * when it contains BOTH an audio-shaped Audio Control and AudioStreaming pair.
     */
    fun hasVendorAudioPair(descriptors: ByteArray): Boolean {
        var hasControl = false
        var hasStreaming = false
        var i = 0
        while (i + 2 <= descriptors.size) {
            val bLength = descriptors[i].toInt() and 0xFF
            if (bLength < 2 || i + bLength > descriptors.size) {
                i += 1
                continue
            }
            val bType = descriptors[i + 1].toInt() and 0xFF
            if (bType == DESC_INTERFACE && bLength >= 9) {
                val ifClass = descriptors[i + OFF_IF_CLASS].toInt() and 0xFF
                val ifSubclass = descriptors[i + OFF_IF_SUBCLASS].toInt() and 0xFF
                val ifProtocol = descriptors[i + OFF_IF_PROTOCOL].toInt() and 0xFF
                if (ifClass == CLASS_VENDOR_SPECIFIC) {
                    if (isAudioControlInterface(ifClass, ifSubclass, ifProtocol, allowVendor = true)) {
                        hasControl = true
                    }
                    if (isAudioStreamingInterface(ifClass, ifSubclass, ifProtocol, allowVendor = true)) {
                        hasStreaming = true
                    }
                }
            }
            i += bLength
        }
        return hasControl && hasStreaming
    }

    data class InterfaceSignature(
        val interfaceClass: Int,
        val interfaceSubclass: Int,
        val interfaceProtocol: Int,
    )

    data class UsbDeviceSummary(
        val id: Int,
        val vendorId: Int,
        val productId: Int,
        val manufacturerName: String?,
        val productName: String?,
        val interfaces: List<InterfaceSignature>,
    )

    /**
     * True when [interfaces] contains BOTH an audio-shaped AudioControl (0x01)
     * and AudioStreaming (0x02) interface validated via
     * [isAudioControlInterface] and [isAudioStreamingInterface].
     *
     * When [vendorOnly] is true, standard `CLASS_AUDIO` (0x01) interfaces are
     * skipped so vendor-specific (`0xFF`) matching requires both roles on `0xFF`.
     */
    fun hasAudioControlAndStreamingPair(
        interfaces: Iterable<InterfaceSignature>,
        vendorOnly: Boolean = false,
    ): Boolean {
        var hasControl = false
        var hasStreaming = false
        for (iface in interfaces) {
            if (vendorOnly && iface.interfaceClass == CLASS_AUDIO) continue
            if (isAudioControlInterface(
                    iface.interfaceClass,
                    iface.interfaceSubclass,
                    iface.interfaceProtocol,
                    allowVendor = true,
                )
            ) {
                hasControl = true
            }
            if (isAudioStreamingInterface(
                    iface.interfaceClass,
                    iface.interfaceSubclass,
                    iface.interfaceProtocol,
                    allowVendor = true,
                )
            ) {
                hasStreaming = true
            }
            if (hasControl && hasStreaming) return true
        }
        return false
    }

    private val VID_PID_IN_ADDRESS_REGEX =
        Regex("""(?:^|[^0-9a-fA-F])([0-9a-fA-F]{4}):([0-9a-fA-F]{4})(?:$|[^0-9a-fA-F])""")

    /**
     * Selects the best USB audio playback device from [devices]. Every
     * candidate must expose a verified AudioControl + AudioStreaming pair via
     * [hasAudioControlAndStreamingPair]. When a routed audio device hint
     * ([routeProductName] / [routeAddress]) is available, prefers the matching
     * device (VID:PID match in [routeAddress], then product/manufacturer name
     * match, preferring standard `CLASS_AUDIO`), falling back to the first
     * qualifying device.
     *
     * The standard-audio bonus only ranks candidates; it is **not** a route
     * match. With [requireRouteMatch] the fallback vanishes: when no candidate
     * actually matches the route hint the function returns null, so a caller
     * that already knows which USB output is routed never streams to the other
     * attached DAC instead.
     */
    fun selectPreferredAudioDevice(
        devices: List<UsbDeviceSummary>,
        routeProductName: String? = null,
        routeAddress: String? = null,
        requireRouteMatch: Boolean = false,
    ): UsbDeviceSummary? {
        val candidates = devices.filter { hasAudioControlAndStreamingPair(it.interfaces) }
        if (candidates.isEmpty()) return null

        val vidPidMatch = routeAddress?.let { VID_PID_IN_ADDRESS_REGEX.find(it) }
        val routeVid = vidPidMatch?.groupValues?.getOrNull(1)?.toIntOrNull(16)
        val routePid = vidPidMatch?.groupValues?.getOrNull(2)?.toIntOrNull(16)
        val normalizedRouteName = routeProductName?.trim().orEmpty()

        var best: UsbDeviceSummary? = null
        var bestScore = Int.MIN_VALUE
        var bestRouteMatched = false
        for (candidate in candidates) {
            var score = 0
            var routeMatched = false
            if (routeVid != null && routePid != null &&
                candidate.vendorId == routeVid && candidate.productId == routePid
            ) {
                score += 1000
                routeMatched = true
            }
            if (normalizedRouteName.isNotEmpty()) {
                val prod = candidate.productName?.trim().orEmpty()
                val full = listOfNotNull(candidate.manufacturerName, candidate.productName)
                    .joinToString(" ").trim()
                val nameScore = when {
                    prod.isNotEmpty() && prod.equals(normalizedRouteName, ignoreCase = true) -> 500
                    full.isNotEmpty() && full.equals(normalizedRouteName, ignoreCase = true) -> 500
                    prod.isNotEmpty() && normalizedRouteName.contains(prod, ignoreCase = true) -> 200
                    normalizedRouteName.length >= 3 && prod.contains(normalizedRouteName, ignoreCase = true) -> 200
                    else -> 0
                }
                if (nameScore > 0) {
                    score += nameScore
                    routeMatched = true
                }
            }
            val hasStandardAudio = candidate.interfaces.any {
                it.interfaceClass == CLASS_AUDIO &&
                    isAudioFunctionInterface(it.interfaceClass, it.interfaceSubclass, it.interfaceProtocol, allowVendor = false)
            }
            if (hasStandardAudio) score += 50
            if (score > bestScore) {
                bestScore = score
                best = candidate
                bestRouteMatched = routeMatched
            }
        }
        if (requireRouteMatch && !bestRouteMatched) return null
        return best
    }

    fun parse(descriptors: ByteArray?): Result {
        if (descriptors == null || descriptors.size < 8) {
            return Result(UAC_NONE, null, null)
        }
        val allowVendor = hasVendorAudioPair(descriptors)
        var uacVersion = UAC_NONE
        var currentAcInterface = -1
        var currentAsInterface = -1
        var currentClass = 0
        var currentSubclass = 0
        var currentAltSetting = 0
        var currentProtocol = 0
        var volumeUnit: FeatureUnitVolume? = null
        var streamingInterface: Int? = null
        var streamingEndpoint: StreamingEndpoint? = null
        var feedbackEndpoint: StreamingEndpoint? = null
        val supportedRates = mutableListOf<Int>()
        val standardRates = STANDARD_SAMPLE_RATES

        // AudioControl topology, used to decide which entities belong to the
        // playback path instead of to a capture (microphone) path:
        //  - clockSources / clockSelectorInputs: the clock graph,
        //  - entitySourceIds: entity or terminal ID -> the ID feeding it,
        //  - terminalClockIds: terminal ID -> bCSourceID (UAC2 only),
        //  - streamingTerminalLinks: AudioStreaming interface -> bTerminalLink,
        //  - volumeCandidates: every Feature Unit with a writable volume.
        val clockSources = mutableListOf<ClockSource>()
        val clockSelectorInputs = mutableMapOf<Int, MutableList<Int>>()
        val clockSelectorInterfaces = mutableMapOf<Int, Int>()
        val clockMultiplierSources = mutableMapOf<Int, Int>()
        val entitySourceIds = mutableMapOf<Int, Int>()
        val terminalClockIds = mutableMapOf<Int, Int>()
        val streamingTerminalLinks = mutableMapOf<Int, Int>()
        val volumeCandidates = mutableListOf<FeatureUnitVolume>()

        // Per-alt-setting FORMAT_TYPE_I accumulators. Descriptors for one alt
        // setting arrive as: AudioStreaming INTERFACE -> AS_GENERAL -> FORMAT_TYPE
        // -> iso OUT endpoint [-> feedback IN endpoint]. We gather them here and
        // flush a completed AltSettingFormat when the next INTERFACE descriptor
        // (or end of blob) closes the current alt setting.
        val altSettingFormats = mutableListOf<AltSettingFormat>()
        var curAsAlt = false
        var curIface = -1
        var curAlt = 0
        var curSubslot = 0
        var curBitRes = 0
        var curChannels = 0
        var curOutEp = -1
        var curOutMaxPacket = 0
        var curFbEp = -1
        var curSampleRateControl = true
        val curRates = mutableListOf<Int>()

        fun flushAltSetting() {
            // A usable alt setting must expose both an iso OUT endpoint and a
            // decoded FORMAT_TYPE_I subslot size.
            if (curAsAlt && curOutEp >= 0 && curSubslot in 1..4) {
                altSettingFormats.add(
                    AltSettingFormat(
                        interfaceNumber = curIface,
                        altSetting = curAlt,
                        endpointAddress = curOutEp,
                        maxPacketSize = curOutMaxPacket,
                        subslotSize = curSubslot,
                        bitResolution = curBitRes,
                        channels = curChannels,
                        feedbackEndpointAddress = if (curFbEp >= 0) curFbEp else null,
                        supportedRates = curRates.distinct().sorted(),
                        sampleRateControlSupported = curSampleRateControl,
                    ),
                )
            }
            curAsAlt = false
            curOutEp = -1
            curOutMaxPacket = 0
            curFbEp = -1
            curSubslot = 0
            curBitRes = 0
            curChannels = 0
            curSampleRateControl = true
            curRates.clear()
        }

        var i = 0
        while (i + 2 <= descriptors.size) {
            val bLength = descriptors[i].toInt() and 0xFF
            if (bLength < 2 || i + bLength > descriptors.size) {
                i += 1 // malformed / truncated: resync one byte at a time
                continue
            }
            val bType = descriptors[i + 1].toInt() and 0xFF

            when (bType) {
                DESC_INTERFACE -> {
                    if (bLength < 9) {
                        flushAltSetting()
                        currentClass = 0
                        currentSubclass = 0
                        i += bLength
                        continue
                    }
                    // A new interface descriptor closes the previous alt setting:
                    // flush whatever FORMAT_TYPE_I + endpoints we accumulated.
                    flushAltSetting()
                    val ifaceNumber = descriptors[i + OFF_IF_NUMBER].toInt() and 0xFF
                    currentClass = descriptors[i + OFF_IF_CLASS].toInt() and 0xFF
                    currentSubclass = descriptors[i + OFF_IF_SUBCLASS].toInt() and 0xFF
                    currentAltSetting = descriptors[i + OFF_IF_ALT].toInt() and 0xFF
                    currentProtocol = descriptors[i + OFF_IF_PROTOCOL].toInt() and 0xFF
                    // Accept both standard audio class (0x01) and vendor-specific
                    // interfaces (0xFF) that carry UAC protocol codes so that
                    // vendor-class DACs are parsed the same way as standard ones.
                    if (isAudioControlInterface(currentClass, currentSubclass, currentProtocol, allowVendor)) {
                        currentAcInterface = ifaceNumber
                        val v = when (currentProtocol) {
                            0x20 -> UAC2
                            0x30 -> UAC3
                            0x00 -> UAC1
                            else -> UAC_NONE
                        }
                        if (v > uacVersion) uacVersion = v
                    } else if (isAudioStreamingInterface(currentClass, currentSubclass, currentProtocol, allowVendor)) {
                        currentAsInterface = ifaceNumber
                        if (uacVersion == UAC_NONE) {
                            val v = when (currentProtocol) {
                                0x20 -> UAC2
                                0x30 -> UAC3
                                0x00 -> UAC1
                                else -> UAC_NONE
                            }
                            if (v != UAC_NONE) uacVersion = v
                        }
                        // The playback interface is only known once an
                        // isochronous OUT endpoint shows up below: a
                        // combo DAC that lists its capture interface
                        // first must not become the streaming target.
                        // Begin accumulating this alt setting's format.
                        curAsAlt = true
                        curIface = ifaceNumber
                        curAlt = currentAltSetting
                    }
                }

                DESC_ENDPOINT -> {
                    // First isochronous OUT endpoint on an AudioStreaming
                    // interface is the exclusive playback target. Also detect
                    // asynchronous feedback IN endpoints (Pillar 3).
                    // Use the helper so vendor-specific (0xFF) AudioStreaming
                    // interfaces are accepted alongside standard CLASS_AUDIO ones.
                    if (isAudioStreamingInterface(currentClass, currentSubclass, currentProtocol, allowVendor) &&
                        bLength >= 7
                    ) {
                        val address = descriptors[i + OFF_EP_ADDRESS].toInt() and 0xFF
                        val attributes = descriptors[i + OFF_EP_ATTRIBUTES].toInt() and 0xFF
                        val maxPacket =
                            (descriptors[i + OFF_EP_MAX_PACKET].toInt() and 0xFF) or
                                ((descriptors[i + OFF_EP_MAX_PACKET + 1].toInt() and 0xFF) shl 8)
                        val isIso = (attributes and 0x03) == XFER_ISOCHRONOUS
                        val isOut = (address and EP_DIR_IN) == 0
                        val isIn = (address and EP_DIR_IN) != 0

                        if (isIso && isOut) {
                            // First isochronous OUT endpoint seen anywhere in
                            // the configuration defines the playback target:
                            // its interface, not "the first AudioStreaming
                            // interface", is the one worth claiming/streaming.
                            if (streamingInterface == null) {
                                streamingInterface = currentAsInterface
                            }
                            // Record the first iso-OUT endpoint of THIS alt
                            // setting (per-alt format enumeration, FIX 3) ...
                            if (curOutEp < 0) {
                                curOutEp = address
                                curOutMaxPacket = maxPacket
                            }
                            // ... and the first iso-OUT across the whole config
                            // (legacy single-endpoint fallback target).
                            if (streamingEndpoint == null) {
                                streamingEndpoint = StreamingEndpoint(
                                    address = address,
                                    interfaceNumber = currentAsInterface,
                                    altSetting = currentAltSetting,
                                    maxPacketSize = maxPacket,
                                )
                            }
                        } else if (isIso && isIn) {
                            val usage = (attributes and 0x30)
                            val feedbackUsage = usage == 0x10
                            val maxPacketIsFeedbackSized = maxPacket in 3..4
                            // An IN endpoint only carries async feedback for a
                            // stream that has an isochronous OUT endpoint in the
                            // same alt setting. Without that requirement an
                            // ordinary asynchronous *capture* data endpoint
                            // (attrs 0x04..0x0C) was mistaken for the feedback
                            // pipe of the DAC.
                            val looksLikeFeedback = curOutEp >= 0 &&
                                (feedbackUsage || maxPacketIsFeedbackSized)
                            if (looksLikeFeedback) {
                                if (curFbEp < 0) curFbEp = address
                                if (feedbackEndpoint == null) {
                                    feedbackEndpoint = StreamingEndpoint(
                                        address = address,
                                        interfaceNumber = currentAsInterface,
                                        altSetting = currentAltSetting,
                                        maxPacketSize = maxPacket,
                                    )
                                }
                            }
                        }
                    }
                }

                DESC_CS_ENDPOINT -> {
                    if (isAudioStreamingInterface(currentClass, currentSubclass, currentProtocol, allowVendor) &&
                        bLength >= 4 && curOutEp >= 0 && curFbEp < 0
                    ) {
                        val subtype = descriptors[i + 2].toInt() and 0xFF
                        if (subtype == 0x01 && (uacVersion == UAC1 || (uacVersion == UAC_NONE && currentProtocol == 0x00))) {
                            val bmAttributes = descriptors[i + 3].toInt() and 0xFF
                            curSampleRateControl = (bmAttributes and 0x01) != 0
                        }
                    }
                }

                DESC_CS_INTERFACE -> {
                    // Class-specific interface descriptors. Byte 2 is the
                    // class-specific subtype. On an Audio Control interface we
                    // look for Feature Units (volume) and Clock Sources (UAC2
                    // sample-clock programming); on an AudioStreaming interface
                    // we decode the per-alt FORMAT_TYPE_I wire format.
                    // Use helpers to accept vendor-specific (0xFF) interfaces.
                    if (isAudioControlInterface(currentClass, currentSubclass, currentProtocol, allowVendor) &&
                        bLength >= 4
                    ) {
                        val subtype = descriptors[i + 2].toInt() and 0xFF
                        val uac2ClockTopology = (uacVersion == UAC2)

                        // Entity ID -> the entity that feeds it (bSourceID), so
                        // the playback path can be walked backwards from the
                        // terminal an AudioStreaming interface is linked to.
                        if (subtype == SUBTYPE_FEATURE_UNIT && bLength >= 5) {
                            val unitId = descriptors[i + 3].toInt() and 0xFF
                            val sourceId = descriptors[i + 4].toInt() and 0xFF
                            if (unitId > 0 && sourceId > 0) entitySourceIds[unitId] = sourceId
                        } else if (subtype == SUBTYPE_OUTPUT_TERMINAL && bLength >= 9) {
                            val terminalId = descriptors[i + 3].toInt() and 0xFF
                            val sourceId = descriptors[i + 7].toInt() and 0xFF
                            if (terminalId > 0) {
                                if (sourceId > 0) entitySourceIds[terminalId] = sourceId
                                // UAC2 OUTPUT_TERMINAL adds bCSourceID at i+8.
                                if (uac2ClockTopology && bLength >= 10) {
                                    val clockId = descriptors[i + 8].toInt() and 0xFF
                                    if (clockId > 0) terminalClockIds[terminalId] = clockId
                                }
                            }
                        } else if (subtype == SUBTYPE_INPUT_TERMINAL &&
                            bLength >= 8 && uac2ClockTopology
                        ) {
                            // UAC2 INPUT_TERMINAL carries bCSourceID at i+7.
                            val terminalId = descriptors[i + 3].toInt() and 0xFF
                            val clockId = descriptors[i + 7].toInt() and 0xFF
                            if (terminalId > 0 && clockId > 0) {
                                terminalClockIds[terminalId] = clockId
                            }
                        } else if (subtype == SUBTYPE_SELECTOR_UNIT && bLength >= 6) {
                            // UAC1/UAC2 selector: bUnitID, bNr(In)Pins,
                            // baSourceID[] ... take the first input as the
                            // traversal edge.
                            val unitId = descriptors[i + 3].toInt() and 0xFF
                            val sourceId = descriptors[i + 5].toInt() and 0xFF
                            if (unitId > 0 && sourceId > 0) entitySourceIds[unitId] = sourceId
                        }

                        if (subtype == SUBTYPE_FEATURE_UNIT && bLength >= 7) {
                            val unitId = descriptors[i + 3].toInt() and 0xFF
                            val isUac2 = (uacVersion == UAC2)
                            val controlSize = if (isUac2) 4 else descriptors[i + 5].toInt() and 0xFF
                            val prefix = if (isUac2) 5 else 6
                            val bitmapBytes = bLength - prefix - 1 // Exclude iFeature.
                            if (uacVersion in UAC1..UAC2 && unitId > 0 &&
                                controlSize in 1..4 && bitmapBytes >= controlSize &&
                                bitmapBytes % controlSize == 0
                            ) {
                                val count = bitmapBytes / controlSize
                                fun controlLow(channel: Int): Int =
                                    descriptors[i + prefix + channel * controlSize].toInt() and 0xFF
                                // UAC2 packs two bits per control (D1..D0 Mute,
                                // D3..D2 Volume; 0b11 = host read/write). UAC1 is
                                // a one-bit-per-control bitmap.
                                val writable = (0 until count).filter { channel ->
                                    val low = controlLow(channel)
                                    if (isUac2) ((low shr 2) and 3) == 3
                                    else (low and CONTROL_VOLUME) != 0
                                }
                                val writableMute = (0 until count).filter { channel ->
                                    val low = controlLow(channel)
                                    if (isUac2) (low and 3) == 3
                                    else (low and CONTROL_MUTE) != 0
                                }
                                val candidate = FeatureUnitVolume(
                                    unitId,
                                    currentAcInterface,
                                    count - 1,
                                    volumeOnMaster = 0 in writable,
                                    writableChannels = writable,
                                    muteOnMaster = 0 in writableMute,
                                    writableMuteChannels = writableMute,
                                )
                                if (candidate.controlChannels.isNotEmpty() ||
                                    candidate.hasMuteControl
                                ) {
                                    volumeCandidates.add(candidate)
                                }
                            }
                        } else if (subtype == SUBTYPE_CLOCK_SOURCE &&
                            uac2ClockTopology && bLength >= 6
                        ) {
                            // UAC2 Clock Source entity:
                            //   i+3 bClockID, i+4 bmAttributes, i+5 bmControls.
                            // bmControls D1..D0 == 0b11 => the sample-frequency
                            // control is host read/write, so SET_CUR may program
                            // it; 0b01 => read-only single fixed rate (guarded by
                            // the caller so SET_CUR is skipped).
                            val clockId = descriptors[i + 3].toInt() and 0xFF
                            val bmControls = descriptors[i + 5].toInt() and 0xFF
                            val programmable =
                                (bmControls and CLOCK_FREQ_CONTROL_MASK) == CLOCK_FREQ_CONTROL_RW
                            // D3..D2 = Clock Validity Control. Any readable
                            // state (read-only 0b01 or read/write 0b11) means
                            // the host may ask whether the clock is locked.
                            val validityReadable =
                                ((bmControls shr CLOCK_VALIDITY_SHIFT) and CLOCK_VALIDITY_MASK) != 0
                            if (clockId > 0 &&
                                clockSources.none { it.clockId == clockId }
                            ) {
                                clockSources.add(
                                    ClockSource(
                                        clockId = clockId,
                                        controlInterface = currentAcInterface,
                                        frequencyProgrammable = programmable,
                                        validityReadable = validityReadable,
                                    ),
                                )
                            }
                        } else if (subtype == SUBTYPE_CLOCK_SELECTOR &&
                            uac2ClockTopology && bLength >= 6
                        ) {
                            // Clock Selector: bClockID, bNrInPins, baCSourceID[]
                            // (UAC2 4.7.2.11). The stream is clocked by one of
                            // those inputs, chosen at runtime.
                            val selectorClockId = descriptors[i + 3].toInt() and 0xFF
                            val pinCount = descriptors[i + 4].toInt() and 0xFF
                            if (selectorClockId > 0) {
                                // Remember which AC interface owns the selector:
                                // CX_CLOCK_SELECTOR_CONTROL must address that
                                // interface, and a device that publishes its
                                // clock graph on a second AC interface would
                                // otherwise reject every pin change.
                                if (currentAcInterface >= 0) {
                                    clockSelectorInterfaces.putIfAbsent(
                                        selectorClockId, currentAcInterface,
                                    )
                                }
                            }
                            if (selectorClockId > 0 && pinCount in 1..32) {
                                val inputs =
                                    clockSelectorInputs.getOrPut(selectorClockId) { mutableListOf() }
                                for (pin in 0 until pinCount) {
                                    val offset = i + 5 + pin
                                    if (offset >= i + bLength) break
                                    val inputId = descriptors[offset].toInt() and 0xFF
                                    if (inputId > 0 && inputId !in inputs) inputs.add(inputId)
                                }
                            }
                        } else if (subtype == SUBTYPE_CLOCK_MULTIPLIER &&
                            uac2ClockTopology && bLength >= 5
                        ) {
                            // Clock Multiplier: bClockID, bSourceID (UAC2
                            // 4.7.2.13). The frequency control lives on the
                            // source clock, so resolution must follow the edge.
                            val multiplierId = descriptors[i + 3].toInt() and 0xFF
                            val sourceId = descriptors[i + 4].toInt() and 0xFF
                            if (multiplierId > 0 && sourceId > 0) {
                                clockMultiplierSources.putIfAbsent(multiplierId, sourceId)
                            }
                        }
                    } else if (isAudioStreamingInterface(currentClass, currentSubclass, currentProtocol, allowVendor) &&
                        bLength >= 4
                    ) {
                        val subtype = descriptors[i + 2].toInt() and 0xFF
                        if (subtype == SUBTYPE_AS_GENERAL && bLength >= 4) {
                            // bTerminalLink (i+3) names the AudioControl
                            // terminal this stream is wired to; UAC1 and UAC2
                            // agree on that offset.
                            if (currentAsInterface >= 0) {
                                val link = descriptors[i + 3].toInt() and 0xFF
                                if (link > 0) streamingTerminalLinks.putIfAbsent(
                                    currentAsInterface, link,
                                )
                            }
                            if (uacVersion == UAC2 && bLength >= 11) {
                                // UAC2 AS_GENERAL carries bNrChannels at i+10
                                // (UAC1 keeps the channel count in
                                // FORMAT_TYPE_I instead).
                                curChannels = descriptors[i + 10].toInt() and 0xFF
                            }
                        } else if (subtype == SUBTYPE_FORMAT_TYPE) {
                            val formatType = descriptors[i + 3].toInt() and 0xFF
                            if (formatType == FORMAT_TYPE_I) {
                                if (uacVersion == UAC2) {
                                    // UAC2 FORMAT_TYPE_I is 6 bytes: bSubslotSize
                                    // @ i+4, bBitResolution @ i+5. Sample rates
                                    // live in the Clock Source, not here.
                                    if (bLength >= 6) {
                                        curSubslot = descriptors[i + 4].toInt() and 0xFF
                                        curBitRes = descriptors[i + 5].toInt() and 0xFF
                                    }
                                } else if ((uacVersion == UAC1 ||
                                        (uacVersion == UAC_NONE && currentProtocol == 0x00)) &&
                                    bLength >= 8
                                ) {
                                    // UAC1 (or an unspecified protocol that is
                                    // byte-compatible with it) FORMAT_TYPE_I:
                                    // bNrChannels @ i+4, bSubframeSize @ i+5,
                                    // bBitResolution @ i+6, bSamFreqType @ i+7.
                                    // UAC3 uses a different layout entirely
                                    // (bSubslotSize/bBitResolution in a
                                    // bFormatType-specific block plus cluster
                                    // descriptors), so it must NOT be read with
                                    // the UAC1 offsets: doing so invented
                                    // formats the sink cannot open. UAC3 leaves
                                    // altSettingFormats empty and streaming is
                                    // rejected later.
                                    curChannels = descriptors[i + 4].toInt() and 0xFF
                                    curSubslot = descriptors[i + 5].toInt() and 0xFF
                                    curBitRes = descriptors[i + 6].toInt() and 0xFF
                                }
                            }
                            // Sample-rate table: UAC1 / unknown FORMAT_TYPE_I and
                            // FORMAT_TYPE_III embed rates after bSamFreqType @ i+7.
                            if ((formatType == FORMAT_TYPE_I || formatType == FORMAT_TYPE_III) &&
                                (uacVersion == UAC1 || (uacVersion == UAC_NONE && currentProtocol == 0x00)) && bLength >= 8
                            ) {
                                val samFreqType = descriptors[i + 7].toInt() and 0xFF
                                if (samFreqType == 0 && bLength >= 14) {
                                    val lower = (descriptors[i + 8].toInt() and 0xFF) or
                                        ((descriptors[i + 9].toInt() and 0xFF) shl 8) or
                                        ((descriptors[i + 10].toInt() and 0xFF) shl 16)
                                    val upper = (descriptors[i + 11].toInt() and 0xFF) or
                                        ((descriptors[i + 12].toInt() and 0xFF) shl 8) or
                                        ((descriptors[i + 13].toInt() and 0xFF) shl 16)
                                    for (r in standardRates) {
                                        if (r in lower..upper) {
                                            supportedRates.add(r)
                                            curRates.add(r)
                                        }
                                    }
                                } else if (samFreqType > 0) {
                                    for (k in 0 until samFreqType) {
                                        val offset = i + 8 + 3 * k
                                        if (offset + 3 <= i + bLength) {
                                            val r = (descriptors[offset].toInt() and 0xFF) or
                                                ((descriptors[offset + 1].toInt() and 0xFF) shl 8) or
                                                ((descriptors[offset + 2].toInt() and 0xFF) shl 16)
                                            // Three raw bytes are not a capability.
                                            // Guard the plausible audio band so a
                                            // malformed descriptor cannot advertise
                                            // a 15 MHz "rate" (found by fuzzing).
                                            if (r in MIN_PLAUSIBLE_RATE..MAX_PLAUSIBLE_RATE) {
                                                supportedRates.add(r)
                                                curRates.add(r)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            i += bLength
        }
        // Flush the final alt setting (no trailing INTERFACE descriptor closes it).
        flushAltSetting()

        // Playback topology: the interface that owns the isochronous OUT
        // endpoint, the terminal it is linked to, and every entity feeding that
        // terminal. Volume units and clocks on the capture path stay out.
        val playbackTerminalId = streamingInterface?.let { streamingTerminalLinks[it] }
        // The linked terminal is normally the USB *input* terminal, which sits
        // UPSTREAM of the Feature Unit, so the chain is walked from each
        // candidate back towards its source and tested for that terminal. Some
        // devices link the OUTPUT terminal instead (downstream of the Feature
        // Unit), so the walk from the terminal is checked as well.
        //
        // The "first candidate" fallback is only legitimate when the playback
        // terminal is unknown: with a known terminal, a Feature Unit that is
        // not on its path belongs to another function (a capture/microphone
        // path, typically listed first by combo DACs) and writing volume to it
        // would move the wrong control.
        val onPlaybackPath = if (playbackTerminalId != null) {
            val terminal: Int = playbackTerminalId
            val fromTerminal = entityChainToSource(terminal, entitySourceIds)
            volumeCandidates.filter { c ->
                terminal in entityChainToSource(c.unitId, entitySourceIds) ||
                    c.unitId in fromTerminal
            }
        } else {
            volumeCandidates
        }
        // Prefer a unit that actually carries volume; a mute-only Feature Unit
        // on the same path must not shadow the volume control. With a known
        // playback terminal, never fall back to an off-path (capture) unit.
        volumeUnit = if (playbackTerminalId != null) {
            onPlaybackPath.firstOrNull { it.controlChannels.isNotEmpty() }
                ?: onPlaybackPath.firstOrNull()
        } else {
            volumeCandidates.firstOrNull { it.controlChannels.isNotEmpty() }
                ?: volumeCandidates.firstOrNull()
        }
        val clockSource = resolvePlaybackClock(
            terminalClockIds = terminalClockIds,
            clockSelectorInputs = clockSelectorInputs,
            clockMultiplierSources = clockMultiplierSources,
            clockSources = clockSources,
            playbackTerminalId = playbackTerminalId,
        )

        return Result(
            uacVersion = uacVersion,
            volumeUnit = volumeUnit,
            streamingInterface = streamingInterface,
            streamingEndpoint = streamingEndpoint,
            feedbackEndpoint = feedbackEndpoint,
            supportedRates = supportedRates.distinct().sorted(),
            clockSource = clockSource,
            altSettingFormats = altSettingFormats.toList(),
            clockSources = clockSources.toList(),
            controlInterface = currentAcInterface,
            playbackTerminalId = playbackTerminalId,
            terminalClockIds = terminalClockIds.toMap(),
            clockSelectorInputs = clockSelectorInputs.mapValues { it.value.toList() },
            clockMultiplierSources = clockMultiplierSources.toMap(),
            clockSelectorInterfaces = clockSelectorInterfaces.toMap(),
        )
    }

    /**
     * Walk upstream from [startId] through the `bSourceID` references of the
     * AudioControl graph and return every entity ID on the way.
     *
     * Bounded so a malformed descriptor claiming a reference cycle cannot spin
     * forever; an unresolved start simply yields an empty chain, which callers
     * treat as "topology unknown" rather than as "not on the playback path".
     */
    private fun entityChainToSource(
        startId: Int?,
        entitySourceIds: Map<Int, Int>,
    ): Set<Int> {
        var current = startId ?: return emptySet()
        val chain = mutableSetOf<Int>()
        while (current > 0 && chain.add(current)) {
            current = entitySourceIds[current] ?: 0
            if (chain.size >= MAX_ENTITY_HOPS) break
        }
        return chain
    }

    /**
     * The Clock Source that statically appears to feed the playback stream.
     *
     * Preference order: the clock wired to the streaming terminal, followed
     * through single-input Clock Selectors and Clock Multipliers; and only when
     * the topology says nothing (or names a multi-input selector, whose active
     * pin is device state this parser cannot read) the single programmable
     * clock in the configuration. The last step is a documented guess for
     * devices whose AC graph is incomplete, not a measured fact; callers with
     * a live connection must use `UsbAudioProtocol.resolveActiveClock` instead.
     */
    private fun resolvePlaybackClock(
        terminalClockIds: Map<Int, Int>,
        clockSelectorInputs: Map<Int, List<Int>>,
        clockMultiplierSources: Map<Int, Int>,
        clockSources: List<ClockSource>,
        playbackTerminalId: Int?,
    ): ClockSource? {
        val wired = playbackTerminalId?.let { terminalClockIds[it] }
        if (wired != null) {
            var current: Int? = wired
            val seen = mutableSetOf<Int>()
            while (current != null && seen.add(current)) {
                clockSources.firstOrNull { it.clockId == current }?.let { return it }
                current = clockSelectorInputs[current]?.takeIf { it.size == 1 }?.get(0)
                    ?: clockMultiplierSources[current]
            }
        }
        return clockSources.singleOrNull { it.frequencyProgrammable }
            ?: clockSources.firstOrNull { it.frequencyProgrammable }
            ?: clockSources.firstOrNull()
    }
}

internal fun interface UsbControlTransfer {
    fun transfer(type: Int, request: Int, value: Int, index: Int, buffer: ByteArray): Int
}

internal class UsbHardwareVolume(
    private val version: Int,
    private val unit: UsbAudioControlParser.FeatureUnitVolume,
    private val transport: UsbControlTransfer,
) {
    private data class Range(val min: Int, val max: Int, val res: Int)

    private companion object {
        /**
         * Raw 0x8000 in a UAC volume range is the -inf / mute marker, not a
         * volume step. A volume request must never write it (that would silently
         * mute the DAC); the quietest writable step is one resolution above it.
         */
        const val MUTE_RAW = -32768
    }

    private var ranges: Map<Int, List<Range>> = emptyMap()
    private var expected: Map<Int, Int>? = null
    var currentDb: Double? = null
        private set
    val ready: Boolean get() = ranges.isNotEmpty() && currentDb != null
    val applied: Boolean get() = ready && expected != null

    /** Quietest raw value a volume request may write for one channel's ranges. */
    private fun effectiveMin(rs: List<Range>): Int {
        val quietest = rs.minByOrNull { it.min } ?: return 0
        return if (quietest.min == MUTE_RAW) quietest.min + quietest.res else quietest.min
    }

    val minDb: Double? get() = ranges.values.maxOfOrNull { effectiveMin(it) }?.div(256.0)
    val maxDb: Double? get() = ranges.values.minOfOrNull { rs -> rs.maxOf { it.max } }?.div(256.0)

    fun invalidate() {
        ranges = emptyMap()
        expected = null
        currentDb = null
    }

    private fun transfer(request: Int, channel: Int, data: ByteArray, write: Boolean = false, cs: Int = 0x02): Boolean = try {
        transport.transfer(if (write) 0x21 else 0xA1, request, (cs shl 8) or channel,
            (unit.unitId shl 8) or unit.interfaceNumber, data) == data.size
    } catch (_: Exception) { false }

    val hasMute: Boolean get() = unit.hasMuteControl

    /** Key-step size: the DAC's own resolution, kept practical (0.5..2 dB). */
    val stepDb: Double get() {
        val res = ranges.values
            .asSequence()
            .flatten()
            .map { it.res }
            .filter { it > 0 }
            .minOrNull() ?: 256
        return (res / 256.0).coerceIn(0.5, 2.0)
    }

    fun getMute(): Boolean? {
        val channels = unit.controlMuteChannels
        if (channels.isEmpty()) return null
        val req = 0x81
        for (channel in channels) {
            val data = ByteArray(1)
            if (!transfer(req, channel, data, write = false, cs = 0x01)) return null
            if (data[0].toInt() == 0) return false
        }
        return true
    }

    fun setMute(muted: Boolean): Boolean {
        val channels = unit.controlMuteChannels
        if (channels.isEmpty()) return false
        val payload = byteArrayOf(if (muted) 1.toByte() else 0.toByte())
        for (channel in channels) {
            if (!transfer(0x01, channel, payload, write = true, cs = 0x01)) return false
        }
        val req = 0x81
        val expected = if (muted) 1 else 0
        for (channel in channels) {
            val data = ByteArray(1)
            if (!transfer(req, channel, data, write = false, cs = 0x01)) return false
            if ((data[0].toInt() and 0xFF) != expected) return false
        }
        return true
    }

    private fun unsigned(data: ByteArray, offset: Int = 0): Int =
        (data[offset].toInt() and 255) or ((data[offset + 1].toInt() and 255) shl 8)

    private fun signed(data: ByteArray, offset: Int = 0): Int = unsigned(data, offset).toShort().toInt()

    private fun read(request: Int, channel: Int, isSigned: Boolean = true): Int? {
        val data = ByteArray(2)
        if (!transfer(request, channel, data)) return null
        return if (isSigned) signed(data) else unsigned(data)
    }

    /** UAC2 GET_RANGE(CS_VOLUME_CONTROL); null when the device only answers UAC1 triplets. */
    private fun readUac2SubRanges(channel: Int): List<Range>? {
        val countBytes = ByteArray(2)
        if (!transfer(0x82, channel, countBytes)) return null
        val count = unsigned(countBytes)
        // Bound the device-supplied allocation to a control-transfer payload.
        if (count !in 1..1024) return null
        val data = ByteArray(2 + count * 6)
        if (!transfer(0x82, channel, data) || unsigned(data) != count) return null
        return (0 until count).map { n ->
            val p = 2 + n * 6
            Range(signed(data, p), signed(data, p + 2), unsigned(data, p + 4))
        }.takeIf { rs -> rs.isNotEmpty() }
    }

    private fun readRanges(channel: Int): List<Range>? {
        val result = when (version) {
            UsbAudioControlParser.UAC1 -> listOf(Range(
                read(0x82, channel) ?: return null,
                read(0x83, channel) ?: return null,
                read(0x84, channel, false) ?: return null,
            ))
            UsbAudioControlParser.UAC2 -> {
                val sub = readUac2SubRanges(channel)
                if (sub != null && sub.all { it.min <= it.max && it.res > 0 }) {
                    sub
                } else {
                    listOf(Range(
                        read(0x82, channel) ?: return null,
                        read(0x83, channel) ?: return null,
                        read(0x84, channel, false) ?: return null,
                    ))
                }
            }
            else -> return null
        }
        // A UAC1 device that supports the full -128 dB span legitimately reports
        // 0x8000 as its minimum, so that value must not be treated as "absent".
        return result.takeIf { rs -> rs.isNotEmpty() && rs.all { it.min <= it.max && it.res > 0 } }
    }

    fun refresh(): Boolean {
        fun fail(): Boolean { invalidate(); return false }
        val channels = unit.controlChannels
        if (channels.isEmpty()) return fail()
        val discovered = mutableMapOf<Int, List<Range>>()
        val values = mutableMapOf<Int, Int>()
        for (channel in channels) {
            // Ranges are static for a connection; only the current value moves.
            val rs = ranges[channel] ?: readRanges(channel) ?: return fail()
            val raw = read(0x81, channel) ?: return fail()
            if (rs.none { raw in it.min..it.max }) return fail()
            discovered[channel] = rs
            values[channel] = raw
        }
        ranges = discovered
        val maxRaw = values.values.maxOrNull() ?: return fail()
        currentDb = maxRaw / 256.0
        // Use per-channel tolerance instead of strict map equality: many DACs
        // quantize SET_CUR writes to an internal lookup table that may differ
        // from the integer floor we computed by ±1 LSB (1/256 dB) or half a
        // `res` step. Without tolerance, expected != values clears the flag and
        // setDb reports "volume_not_verified" even though attenuation was applied.
        val exp = expected
        if (exp != null) {
            val withinTolerance = exp.keys == values.keys && exp.all { (ch, expRaw) ->
                val actual = values[ch] ?: return@all false
                // Narrow tolerance to ±1 raw LSB (1/256 dB). A full resolution step (res)
                // must not count as applied.
                val tol = 1
                kotlin.math.abs(actual - expRaw) <= tol
            }
            if (!withinTolerance) expected = null
        }
        return true
    }

    fun setDb(db: Double): Boolean {
        expected = null
        if (!db.isFinite()) { invalidate(); return false }
        if (!refresh()) return false
        val targets = mutableMapOf<Int, Int>()
        for ((channel, rs) in ranges) {
            // Clamp into what the device can actually do: a request below the
            // quietest writable step (or above the loudest one, e.g. after a
            // negative calibration offset) becomes that step instead of a
            // refusal. Rounding still favours attenuation inside the range. The
            // 0x8000 mute marker is never a write target: when a device reports
            // it as its minimum, the floor becomes one resolution above it.
            val lo = effectiveMin(rs)
            val hi = rs.maxOf { it.max }
            if (lo > hi) { invalidate(); return false }
            val target = kotlin.math.floor(db * 256.0).coerceIn(lo.toDouble(), hi.toDouble())
            targets[channel] = rs.filter { it.min <= target }.maxOfOrNull { r ->
                r.min + ((minOf(target, r.max.toDouble()) - r.min) / r.res).toInt() * r.res
            } ?: lo
        }
        for ((channel, raw) in targets) {
            val data = byteArrayOf(raw.toByte(), (raw shr 8).toByte())
            if (!transfer(0x01, channel, data, write = true)) { invalidate(); return false }
        }
        expected = targets
        if (!refresh()) return false
        return applied
    }
}

internal object UsbAudioProtocol {
    const val CS_MUTE = 0x01
    const val CS_VOLUME = 0x02

    data class ControlRequest(
        val requestType: Int,
        val request: Int,
        val value: Int,
        val index: Int,
        val length: Int,
    )

    fun buildControlRequest(
        write: Boolean,
        cs: Int,
        unitId: Int,
        interfaceNumber: Int,
        channel: Int,
        length: Int,
    ): ControlRequest {
        val requestType = if (write) 0x21 else 0xA1
        val request = if (write) 0x01 else 0x81  // SET_CUR = 0x01, GET_CUR = 0x81 on both UAC1 and UAC2
        val value = (cs shl 8) or (channel and 0xFF)
        val index = (unitId shl 8) or (interfaceNumber and 0xFF)
        return ControlRequest(requestType, request, value, index, length)
    }

    fun buildMuteRequest(
        write: Boolean,
        unitId: Int,
        interfaceNumber: Int,
        channel: Int,
        uacVersion: Int = 2,
    ): ControlRequest = buildControlRequest(write, CS_MUTE, unitId, interfaceNumber, channel, length = 1)

    fun buildVolumeRequest(
        write: Boolean,
        unitId: Int,
        interfaceNumber: Int,
        channel: Int,
        uacVersion: Int = 2,
    ): ControlRequest = buildControlRequest(write, CS_VOLUME, unitId, interfaceNumber, channel, length = 2)

    /**
     * Valid bits per sample the native sink can actually pack into a subslot.
     * `UsbAudioSink::Open` accepts 16, 24 and 32 only; anything else (18/20/25
     * bit packed formats exist in the wild) would be selected here and then
     * refused when the endpoint is opened.
     */
    private val PACKABLE_BIT_DEPTHS = setOf(16, 24, 32)

    // UAC1 and UAC2 share the bRequest values; the direction lives in bit 7
    // of bRequest, not in bmRequestType. A GET issued as 0x01 is a SET_CUR and
    // is rejected/stalled by conformant devices.
    private const val REQ_CUR = 0x01
    private const val REQ_GET_CUR = 0x81
    private const val REQ_RANGE = 0x02
    private const val REQ_GET_RANGE = 0x82
    private const val CS_SAM_FREQ_CONTROL = 0x0100
    private const val CS_CLOCK_VALID_CONTROL = 0x0200
    private const val CX_CLOCK_SELECTOR_CONTROL = 0x0100

    /** Bound on a device-supplied subrange count (2 + 1024*12 bytes payload). */
    private const val MAX_RANGE_SUBRANGES = 1024

    fun mixerConfirmed(applied: Boolean, routedDevice: Int, rate: Int, encoding: Int, mixerRate: Int, mixerEncoding: Int): Boolean =
        applied && routedDevice > 0 && rate > 0 && encoding > 0 && rate == mixerRate && encoding == mixerEncoding

    /**
     * The stream the caller asked for, as the caller must be able to recognise
     * it again.
     *
     * [bitDepth] is the *requested* depth, not the container the endpoint was
     * opened with: comparing the request against the wire size made a 16-bit
     * track on a 24-bit-only DAC look like a format change on every call, so
     * the stream was torn down and restarted forever. The wire resolution is
     * what the plugin publishes as its confirmed direct-stream status.
     */
    data class StreamFormat(
        val sampleRate: Int,
        /** Requested depth (what [matches] compares). */
        val bitDepth: Int,
        /** Requested channel count (what [matches] compares). */
        val channels: Int,
        /** Wire bit resolution of the opened alt setting (what status reports). */
        val wireBitDepth: Int = bitDepth,
        /** Channel count of the opened alt setting (what status reports). */
        val wireChannels: Int = channels,
    ) {
        fun matches(rate: Int, depth: Int, count: Int, nativeActive: Boolean): Boolean =
            // A request that fits the already-open wire container is the same
            // stream: a 16- or 24-bit track can share a 24/32-bit endpoint by
            // zero-padding, so changing depth must not tear the endpoint down
            // (each restart is an audible gap). Only a request wider than the
            // container needs a new alt setting.
            nativeActive && sampleRate == rate && channels == count &&
                depth in 16..wireBitDepth
    }

    /**
     * Pick the alt setting whose wire format can carry the requested sample
     * rate / bit depth / channel layout.
     *
     * Every candidate is an alt setting that exposes an isochronous OUT
     * endpoint (capture-only alts never enter [UsbAudioControlParser.Result.altSettingFormats]),
     * so ALL playback interfaces compete, not just the one that happened to
     * own the first iso-OUT endpoint. Ties break deterministically on
     * bit resolution, then subslot size, then interface number, then alt
     * setting number.
     *
     * The channel count must match exactly (an alt that advertises none is
     * treated as the requested one). Duplicating, padding or dropping channels
     * to fit a different layout would change the samples, which Bit-Perfect must
     * never do silently, so such a track is refused with `format_unsupported`.
     */
    fun selectFormat(parsed: UsbAudioControlParser.Result, rate: Int, depth: Int, channels: Int): UsbAudioControlParser.AltSettingFormat? {
        if (rate <= 0 || channels <= 0 || depth !in listOf(16, 24, 32) || parsed.uacVersion !in 1..2) return null
        return parsed.altSettingFormats.filter { fmt ->
            // Defence in depth: the parser only enumerates iso-OUT alts, but a
            // capture endpoint address must never be selected even if one slips
            // into the candidate list.
            fmt.endpointAddress and 0x80 == 0 &&
                fmt.altSetting > 0 && fmt.subslotSize in 2..4 &&
                (fmt.channels == 0 || fmt.channels == channels) &&
                // The sink can only pack 16/24/32 valid bits into a subslot
                // (`UsbAudioSink::Open` rejects every other depth). A 20-bit or
                // 18-bit alt fits "depth..subslotSize*8" numerically but would
                // be opened and then refused downstream, so it must never win
                // the selection.
                fmt.bitResolution in PACKABLE_BIT_DEPTHS &&
                fmt.bitResolution in depth..(fmt.subslotSize * 8) &&
                (if (parsed.uacVersion == 2) true else rate in fmt.supportedRates)
        }.minWithOrNull(
            compareBy(
                { it.bitResolution },
                { it.subslotSize },
                { it.interfaceNumber },
                { it.altSetting },
            ),
        )
    }

    /**
     * The Clock Source actually driving the playback stream, resolved against
     * live device state, together with the selector state the resolution had to
     * read to say so.
     *
     * When the streaming terminal is wired through a multi-input Clock Selector,
     * the active pin is read with GET_CUR(CX_CLOCK_SELECTOR_CONTROL):
     * bmRequestType 0xA1, bRequest 0x01, wValue 0x0100, wIndex
     * (selectorId shl 8) | controlInterface, one byte, 1-based pin number. A
     * failed or out-of-range pin read fails the whole resolution: programming a
     * guessed clock would tune a different part of the DAC to the wrong rate, so
     * the caller must refuse the stream instead.
     *
     * [selectorId] / [pin] are non-null only when the path runs through such a
     * multi-input selector; [selectorInterface] is the AudioControl interface
     * that owns it. When the topology names no clock entity at all, the static
     * best guess from [UsbAudioControlParser.Result.clockSource] is kept with
     * null selector fields.
     */
    data class ActiveClockSelection(
        val clock: UsbAudioControlParser.ClockSource,
        val selectorId: Int?,
        val pin: Int?,
        val selectorInterface: Int? = null,
    )

    fun resolveActiveClockSelection(
        transport: UsbControlTransfer,
        parsed: UsbAudioControlParser.Result,
    ): ActiveClockSelection? {
        val wired = parsed.playbackTerminalId?.let { parsed.terminalClockIds[it] }
            ?: return parsed.clockSource?.let { ActiveClockSelection(it, null, null) }
        var current: Int? = wired
        val seen = mutableSetOf<Int>()
        var selectorId: Int? = null
        var pin: Int? = null
        var selectorInterface: Int? = null
        while (current != null && seen.add(current)) {
            parsed.clockSources.firstOrNull { it.clockId == current }?.let {
                return ActiveClockSelection(it, selectorId, pin, selectorInterface)
            }
            val inputs = parsed.clockSelectorInputs[current]
            if (inputs != null) {
                if (inputs.size == 1) {
                    current = inputs[0]
                    continue
                }
                // Multi-input selector: the active pin is device state, so a
                // failed or out-of-range read must fail the whole resolution
                // (programming a guessed pin would clock the DAC from the
                // wrong source).
                val interfaceNumber = parsed.clockSelectorInterfaces[current]
                    ?: parsed.controlInterface
                val readPin = readSelectorPin(transport, current, interfaceNumber)
                    ?: return null
                val next = inputs.getOrNull(readPin - 1) ?: return null
                selectorId = current
                pin = readPin
                selectorInterface = interfaceNumber
                current = next
                continue
            }
            val source = parsed.clockMultiplierSources[current]
            if (source != null) {
                current = source
                continue
            }
            // Dangling reference: the descriptor graph is inconsistent, so keep
            // the static guess rather than inventing a clock.
            return parsed.clockSource?.let { ActiveClockSelection(it, null, null) }
        }
        // Reference cycle in the clock graph: fail safe.
        return null
    }

    fun resolveActiveClock(
        transport: UsbControlTransfer,
        parsed: UsbAudioControlParser.Result,
    ): UsbAudioControlParser.ClockSource? = resolveActiveClockSelection(transport, parsed)?.clock

    private fun readSelectorPin(
        transport: UsbControlTransfer,
        selectorClockId: Int,
        controlInterface: Int,
    ): Int? {
        if (controlInterface < 0) return null
        return try {
            val data = ByteArray(1)
            val read = transport.transfer(
                0xA1, REQ_GET_CUR, CX_CLOCK_SELECTOR_CONTROL,
                (selectorClockId shl 8) or controlInterface, data,
            )
            if (read != 1) null else data[0].toInt() and 0xFF
        } catch (_: Exception) {
            null
        }
    }

    enum class RateSetResult {
        VERIFIED,
        UNVERIFIED_READBACK_UNSUPPORTED,
        FAILED,

        /**
         * No pin could deliver the rate **and** the Clock Selector could not be
         * put back on its original pin. Distinct from [FAILED] because the DAC
         * is now left clocked from a source that was just proven unusable, so
         * the caller must not treat the device as merely "rate unsupported".
         */
        SELECTOR_RESTORE_FAILED;

        val isSuccess: Boolean get() = this == VERIFIED || this == UNVERIFIED_READBACK_UNSUPPORTED
    }

    fun setSampleRateWithResult(
        transport: UsbControlTransfer, version: Int, clock: UsbAudioControlParser.ClockSource?,
        endpoint: Int, rate: Int, fixedUac1: Boolean,
    ): RateSetResult {
        if (rate <= 0 || version !in 1..2) return RateSetResult.FAILED
        val uac2Clock = if (version == 2) clock ?: return RateSetResult.FAILED else null
        val size = if (version == 2) 4 else 3
        if (size == 3 && rate > 0xFFFFFF) return RateSetResult.FAILED
        val index = if (uac2Clock != null) (uac2Clock.clockId shl 8) or uac2Clock.controlInterface else endpoint
        val setType = if (version == 2) 0x21 else 0x22
        val programmable = if (uac2Clock != null) uac2Clock.frequencyProgrammable else !fixedUac1
        return try {
            if (programmable) {
                val data = ByteArray(size) { (rate shr (8 * it)).toByte() }
                if (transport.transfer(setType, 1, 0x100, index, data) != size) return RateSetResult.FAILED
            }
            val data = ByteArray(size)
            val readRes = transport.transfer(setType or 0x80, REQ_GET_CUR, 0x100, index, data)
            if (readRes != size) {
                if (version == 1) {
                    return RateSetResult.UNVERIFIED_READBACK_UNSUPPORTED
                }
                return RateSetResult.FAILED
            }
            val actual = data.indices.fold(0L) { acc, i -> acc or ((data[i].toLong() and 255) shl (8 * i)) }
            if (actual == rate.toLong()) RateSetResult.VERIFIED else RateSetResult.FAILED
        } catch (_: Exception) { RateSetResult.FAILED }
    }

    fun setSampleRate(
        transport: UsbControlTransfer, version: Int, clock: UsbAudioControlParser.ClockSource?,
        endpoint: Int, rate: Int, fixedUac1: Boolean,
    ): Boolean = setSampleRateWithResult(transport, version, clock, endpoint, rate, fixedUac1) == RateSetResult.VERIFIED

    /**
     * True when the DAC reports the clock as locked.
     *
     * A clock with no readable validity control cannot be asked, so it is
     * accepted ("unknown" must not mean "broken", or every DAC that omits the
     * control would be refused). Otherwise `GET_CUR(CS_CLOCK_VALID_CONTROL)`
     * (`0xA1 / 0x81 / 0x0200 / (clockId shl 8) | interface`, one byte) is read:
     * 0 means unlocked, non-zero means valid. A failed transfer is judged valid
     * too: a control-pipe hiccup is not evidence about the clock.
     *
     * This is a **post-condition** check, never a pre-condition: a UAC2 clock
     * legitimately reports 0 until `SET_CUR(CS_SAM_FREQ_CONTROL)` programmes it,
     * so using it to decide whether to try a clock would refuse working DACs.
     */
    fun isClockValid(
        transport: UsbControlTransfer,
        clock: UsbAudioControlParser.ClockSource,
    ): Boolean {
        if (!clock.validityReadable) return true
        if (clock.clockId <= 0 || clock.controlInterface < 0) return true
        val data = ByteArray(1)
        val read = try {
            transport.transfer(
                0xA1, REQ_GET_CUR, CS_CLOCK_VALID_CONTROL,
                (clock.clockId shl 8) or clock.controlInterface, data,
            )
        } catch (_: Exception) {
            return true
        }
        if (read != 1) return true
        return (data[0].toInt() and 0xFF) != 0
    }

    /**
     * Selects one input pin (1-based) of a UAC2 Clock Selector with
     * `SET_CUR(CX_CLOCK_SELECTOR_CONTROL)`:
     * `0x21 / 0x01 / 0x0100 / (selectorId shl 8) | controlInterface`, one byte.
     */
    fun setClockSelectorPin(
        transport: UsbControlTransfer,
        selectorId: Int,
        controlInterface: Int,
        pin: Int,
    ): Boolean {
        if (selectorId <= 0 || controlInterface < 0 || pin !in 1..255) return false
        return try {
            transport.transfer(
                0x21, REQ_CUR, CX_CLOCK_SELECTOR_CONTROL,
                (selectorId shl 8) or controlInterface, byteArrayOf(pin.toByte()),
            ) == 1
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Programs the playback sample rate on whichever clock the stream actually
     * uses, switching the Clock Selector when the current source cannot deliver
     * [rate].
     *
     * UAC1 has no clock entity, so the request goes to the streaming endpoint
     * exactly as before. For UAC2 the path is resolved live and the current
     * clock is **always** attempted first: `CLOCK_VALID` may legitimately read 0
     * until the clock has been programmed, so validity must never be used to
     * skip a clock before trying it. It is only a post-condition - a rate counts
     * as programmed when the read-back matches **and** the clock then reports
     * itself valid.
     *
     * When that fails or stays invalid and a multi-input selector is on the
     * path, every *other* pin is tried in order (set the pin, program the rate,
     * require success and post-validity) and the first working pin is kept, as
     * that is now the stream's clock. When no pin can deliver the rate the
     * selector is restored to its original pin (retried once) so the DAC is not
     * left pointing at a source that was just proven unusable; a restore that
     * fails both times returns [RateSetResult.SELECTOR_RESTORE_FAILED].
     */
    fun programPlaybackClock(
        transport: UsbControlTransfer,
        parsed: UsbAudioControlParser.Result,
        endpoint: Int,
        rate: Int,
        fixedUac1: Boolean,
    ): RateSetResult {
        if (rate <= 0) return RateSetResult.FAILED
        if (parsed.uacVersion == UsbAudioControlParser.UAC1) {
            return setSampleRateWithResult(transport, 1, null, endpoint, rate, fixedUac1)
        }
        if (parsed.uacVersion != UsbAudioControlParser.UAC2) return RateSetResult.FAILED
        val selection = resolveActiveClockSelection(transport, parsed) ?: return RateSetResult.FAILED
        // No validity pre-check: an unprogrammed clock is expected to report 0.
        attemptClockProgram(transport, selection.clock, endpoint, rate)?.let { return it }
        val selectorId = selection.selectorId ?: return RateSetResult.FAILED
        val originalPin = selection.pin ?: return RateSetResult.FAILED
        val interfaceNumber = selection.selectorInterface
            ?: parsed.clockSelectorInterfaces[selectorId]
            ?: parsed.controlInterface
        val inputs = parsed.clockSelectorInputs[selectorId] ?: return RateSetResult.FAILED
        if (interfaceNumber < 0) return RateSetResult.FAILED
        for ((pinIndex, inputId) in inputs.withIndex()) {
            val pin = pinIndex + 1
            if (pin == originalPin) continue
            val clock = parsed.clockSources.firstOrNull { it.clockId == inputId } ?: continue
            // Validity is judged after the attempt, never before it.
            if (!setClockSelectorPin(transport, selectorId, interfaceNumber, pin)) continue
            attemptClockProgram(transport, clock, endpoint, rate)?.let { return it }
        }
        if (setClockSelectorPin(transport, selectorId, interfaceNumber, originalPin)) {
            return RateSetResult.FAILED
        }
        // The DAC is still pointing at a source just proven unusable: retry once
        // before reporting that the selector itself could not be restored.
        if (setClockSelectorPin(transport, selectorId, interfaceNumber, originalPin)) {
            return RateSetResult.FAILED
        }
        return RateSetResult.SELECTOR_RESTORE_FAILED
    }

    /**
     * Programs [rate] on [clock] and accepts it only when the read-back matches
     * **and** the clock reports itself valid afterwards. Null means "this clock
     * cannot deliver the rate" so the caller may try the next selector pin.
     *
     * The order matters: `SET_CUR(CS_SAM_FREQ_CONTROL)` comes first, because a
     * UAC2 clock is allowed to report 0 validity until it is programmed.
     */
    private fun attemptClockProgram(
        transport: UsbControlTransfer,
        clock: UsbAudioControlParser.ClockSource,
        endpoint: Int,
        rate: Int,
    ): RateSetResult? {
        val attempt = setSampleRateWithResult(transport, 2, clock, endpoint, rate, false)
        if (!attempt.isSuccess) return null
        return if (isClockValid(transport, clock)) attempt else null
    }

    /**
     * The sample rates a UAC2 Clock Source advertises, read with
     * `GET_RANGE(CS_SAM_FREQ_CONTROL)`: `0xA1 / 0x02 / 0x0100 /
     * (clockId shl 8) | interface`.
     *
     * The count is read first (2 bytes), then `2 + count * 12` bytes of subranges
     * (4-byte min, 4-byte max, 4-byte resolution each). A single-valued subrange
     * contributes its exact rate; a wider one contributes the standard rates it
     * contains, because a continuous range cannot be enumerated exactly and this
     * function must not fabricate a rate table either.
     */
    fun queryClockRates(
        transport: UsbControlTransfer,
        clock: UsbAudioControlParser.ClockSource,
    ): List<Int> {
        if (clock.clockId <= 0 || clock.controlInterface < 0) return emptyList()
        val index = (clock.clockId shl 8) or clock.controlInterface
        val countBytes = ByteArray(2)
        val countRead = try {
            transport.transfer(0xA1, REQ_GET_RANGE, CS_SAM_FREQ_CONTROL, index, countBytes)
        } catch (_: Exception) {
            return emptyList()
        }
        if (countRead != 2) return emptyList()
        val count = (countBytes[0].toInt() and 0xFF) or ((countBytes[1].toInt() and 0xFF) shl 8)
        if (count !in 1..MAX_RANGE_SUBRANGES) return emptyList()
        val data = ByteArray(2 + count * 12)
        val dataRead = try {
            transport.transfer(0xA1, REQ_GET_RANGE, CS_SAM_FREQ_CONTROL, index, data)
        } catch (_: Exception) {
            return emptyList()
        }
        if (dataRead != data.size) return emptyList()
        val reported = (data[0].toInt() and 0xFF) or ((data[1].toInt() and 0xFF) shl 8)
        if (reported != count) return emptyList()
        val rates = sortedSetOf<Int>()
        for (n in 0 until count) {
            val offset = 2 + n * 12
            val min = readRangeRate(data, offset)
            val max = readRangeRate(data, offset + 4)
            if (min <= 0 || max < min) continue
            if (min == max) {
                rates.add(min)
            } else {
                for (rate in STANDARD_SAMPLE_RATES) {
                    if (rate >= min && rate <= max) rates.add(rate)
                }
            }
        }
        return rates.toList()
    }

    /**
     * Sample rates the playback stream can be set to, without inventing any.
     *
     * UAC1 reports the rates from its FORMAT_TYPE descriptors. UAC2 asks the
     * active clock for its range and, when the device publishes none, falls back
     * to the clock's current value only. Every failure returns an empty list so
     * callers can say "unknown" instead of offering rates the DAC never claimed.
     */
    fun queryPlaybackRates(
        transport: UsbControlTransfer,
        parsed: UsbAudioControlParser.Result,
    ): List<Int> {
        if (parsed.uacVersion == UsbAudioControlParser.UAC1) return parsed.supportedRates
        if (parsed.uacVersion != UsbAudioControlParser.UAC2) return emptyList()
        if (parsed.controlInterface < 0) return emptyList()
        val clock = resolveActiveClockSelection(transport, parsed)?.clock ?: return emptyList()
        val ranged = queryClockRates(transport, clock)
        if (ranged.isNotEmpty()) return ranged
        if (clock.clockId <= 0 || clock.controlInterface < 0) return emptyList()
        val data = ByteArray(4)
        val read = try {
            transport.transfer(
                0xA1, REQ_GET_CUR, CS_SAM_FREQ_CONTROL,
                (clock.clockId shl 8) or clock.controlInterface, data,
            )
        } catch (_: Exception) {
            return emptyList()
        }
        if (read != 4) return emptyList()
        val current = readRangeRate(data, 0)
        return if (current > 0) listOf(current) else emptyList()
    }

    /** Little-endian 32-bit rate, clamped to 0 for values no stream can use. */
    private fun readRangeRate(data: ByteArray, offset: Int): Int {
        if (offset < 0 || offset + 4 > data.size) return 0
        val value =
            (data[offset].toLong() and 0xFF) or
                ((data[offset + 1].toLong() and 0xFF) shl 8) or
                ((data[offset + 2].toLong() and 0xFF) shl 16) or
                ((data[offset + 3].toLong() and 0xFF) shl 24)
        return if (value in 1..0xFFFFFF) value.toInt() else 0
    }
}

