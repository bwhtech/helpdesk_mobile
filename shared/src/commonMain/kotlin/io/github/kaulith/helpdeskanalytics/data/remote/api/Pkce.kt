package io.github.kaulith.helpdeskanalytics.data.remote.api

internal expect fun secureRandomBytes(count: Int): ByteArray

internal expect fun sha256(bytes: ByteArray): ByteArray
