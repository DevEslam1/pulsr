package com.pulsr.music

data class MbcBandConfig(
    val cutoffFrequency: Float,
    val attackTime: Float,
    val releaseTime: Float,
    val ratio: Float,
    val threshold: Float,
    val kneeWidth: Float,
    val postGain: Float
)

data class LimiterConfig(
    val attackTime: Float,
    val releaseTime: Float,
    val ratio: Float,
    val threshold: Float,
    val postGain: Float
)

data class DynamicsPresetConfig(
    val name: String,
    val label: String,
    val description: String,
    val bands: List<MbcBandConfig>,
    val limiter: LimiterConfig
)
