package io.github.kaulith.helpdeskanalytics.data.remote.api

import java.security.MessageDigest
import java.security.SecureRandom

internal actual fun secureRandomBytes(count: Int): ByteArray = ByteArray(count).also { SecureRandom().nextBytes(it) }

internal actual fun sha256(bytes: ByteArray): ByteArray = MessageDigest.getInstance("SHA-256").digest(bytes)
