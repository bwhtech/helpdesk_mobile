package io.github.kaulith.helpdeskanalytics.data.remote.api

import kotlin.io.encoding.Base64
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

class PkceTest {

    @Test
    fun `sha256 matches the fips 180 vector`() {
        assertEquals(
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
            sha256("abc".encodeToByteArray()).toHexString()
        )
    }

    @Test
    fun `the challenge of the rfc 7636 verifier is the one the rfc gives`() {
        val challenge = Base64.UrlSafe.withPadding(Base64.PaddingOption.ABSENT)
            .encode(sha256("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk".encodeToByteArray()))

        assertEquals("E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM", challenge)
    }

    @Test
    fun `secure random bytes come in the count asked and differ per draw`() {
        val first = secureRandomBytes(32)

        assertEquals(32, first.size)
        assertFalse(first.contentEquals(secureRandomBytes(32)))
    }
}
