package io.github.kaulith.helpdeskanalytics.data.local.credentials

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import io.github.kaulith.helpdeskanalytics.data.local.profiles.ProfileStore
import org.junit.Assert.assertNull
import org.junit.Test
import java.security.KeyStore

class TransferredCredentialsTest {

    private val context = ApplicationProvider.getApplicationContext<Context>()

    @Test
    fun credentials_that_lost_their_keystore_key_are_deleted() {
        CredentialsManager(context, CredentialsManager.keystoreAead(context), ProfileStore(context))
            .saveCredentials("https://helpdesk.example.com", "admin_key", "admin_secret")
        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            .deleteEntry("helpdesk_credentials_master_key")

        val credentials =
            CredentialsManager(context, CredentialsManager.keystoreAead(context), ProfileStore(context))

        assertNull(credentials.getSiteUrl())
    }
}
