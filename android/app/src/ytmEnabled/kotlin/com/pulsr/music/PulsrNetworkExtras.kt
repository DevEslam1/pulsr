package com.pulsr.music

import androidx.media3.datasource.okhttp.OkHttpDataSource
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.OkHttpClient
import okhttp3.brotli.BrotliInterceptor
import okhttp3.dnsoverhttps.DnsOverHttps
import java.net.InetAddress

/**
 * Optional OkHttp 5 & Media3 networking helpers scoped strictly to the
 * `dev` and `ytm` flavors (excluded from `prod` / Pulsr Pure builds).
 */
object PulsrNetworkExtras {

    /**
     * Attaches transparent Brotli decompression and optional Cloudflare
     * DNS-over-HTTPS (DoH) to an [OkHttpClient.Builder] to reduce Innertube
     * payload sizes and improve resilience on throttled ISP resolvers.
     */
    fun enhanceBuilder(
        builder: OkHttpClient.Builder,
        enableBrotli: Boolean = true,
        enableCloudflareDoh: Boolean = false,
    ): OkHttpClient.Builder {
        if (enableBrotli) {
            builder.addInterceptor(BrotliInterceptor)
        }
        if (enableCloudflareDoh) {
            val bootstrapClient = OkHttpClient()
            val doh = DnsOverHttps.Builder()
                .client(bootstrapClient)
                .url("https://cloudflare-dns.com/dns-query".toHttpUrl())
                .bootstrapDnsHosts(
                    InetAddress.getByName("1.1.1.1"),
                    InetAddress.getByName("1.0.0.1"),
                )
                .build()
            builder.dns(doh)
        }
        return builder
    }

    /**
     * Builds a Media3 [OkHttpDataSource.Factory] backed by Pulsr's shared
     * OkHttp 5 connection pool (HTTP/2 multiplexing + TLS session reuse).
     */
    fun createMedia3DataSourceFactory(
        client: OkHttpClient,
        userAgent: String? = null,
    ): OkHttpDataSource.Factory {
        val factory = OkHttpDataSource.Factory(client)
        if (!userAgent.isNullOrBlank()) {
            factory.setUserAgent(userAgent)
        }
        return factory
    }
}
