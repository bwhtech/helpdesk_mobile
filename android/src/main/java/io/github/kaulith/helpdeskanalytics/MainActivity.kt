package io.github.kaulith.helpdeskanalytics

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import io.github.kaulith.helpdeskanalytics.data.local.credentials.CredentialsManager
import io.github.kaulith.helpdeskanalytics.data.local.preferences.PreferencesManager
import io.github.kaulith.helpdeskanalytics.data.remote.api.OAuthClient
import io.github.kaulith.helpdeskanalytics.ui.navigation.PendingTicket
import io.github.kaulith.helpdeskanalytics.ui.navigation.AppNavGraph
import io.github.kaulith.helpdeskanalytics.ui.screens.auth.OAuthRedirectHolder
import io.github.kaulith.helpdeskanalytics.ui.theme.HelpDeskAnalyticsTheme
import org.koin.android.ext.android.inject

class MainActivity : ComponentActivity() {

    private val preferencesManager: PreferencesManager by inject()
    private val oAuthRedirectHolder: OAuthRedirectHolder by inject()
    private val credentialsManager: CredentialsManager by inject()

    private val pendingTicket = mutableStateOf<PendingTicket?>(null)

    private val requestNotificationPermission = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { /* permission result: the system handles showing and hiding notifications */ }

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        requestNotificationPermissionIfNeeded()
        pendingTicket.value = PendingTicket.from(intent)
        forwardOAuthRedirect(intent)
        enableEdgeToEdge()
        setContent {
            val themeMode by preferencesManager.themeMode.collectAsState(initial = "system")
            val dynamicColor by preferencesManager.dynamicColor.collectAsState(initial = true)
            val colorScheme by preferencesManager.colorScheme.collectAsState(initial = "ocean")

            HelpDeskAnalyticsTheme(
                themeMode = themeMode,
                dynamicColor = dynamicColor,
                colorSchemeKey = colorScheme
            ) {
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = MaterialTheme.colorScheme.background
                ) {
                    AppNavGraph(
                        pendingTicket = pendingTicket.value,
                        onPendingTicketHandled = {
                            pendingTicket.value = null
                            PendingTicket.clearFrom(intent)
                        }
                    )
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        pendingTicket.value = PendingTicket.from(intent)
        forwardOAuthRedirect(intent)
    }

    // The browser hands the authorization code back as a deep link, not a result.
    private fun forwardOAuthRedirect(intent: Intent?) {
        val uri = intent?.data ?: return
        val isSigningIn = credentialsManager.getOAuthRequest() != null
        if (uri.host == OAuthClient.REDIRECT_HOST && isSigningIn) oAuthRedirectHolder.submit(uri)
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestNotificationPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
        }
    }
}
