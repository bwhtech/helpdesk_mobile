package io.github.kaulith.helpdeskanalytics.di

import io.github.kaulith.helpdeskanalytics.data.local.credentials.CredentialsManager
import io.github.kaulith.helpdeskanalytics.data.local.credentials.KeychainCredentialsManager
import io.github.kaulith.helpdeskanalytics.data.local.database.AppDatabase
import io.github.kaulith.helpdeskanalytics.data.local.database.appDatabase
import io.github.kaulith.helpdeskanalytics.data.local.preferences.PreferencesManager
import io.github.kaulith.helpdeskanalytics.data.local.preferences.createPreferencesDataStore
import io.github.kaulith.helpdeskanalytics.data.local.profiles.ProfileStore
import io.github.kaulith.helpdeskanalytics.data.local.profiles.UserDefaultsProfileStorage
import io.github.kaulith.helpdeskanalytics.data.remote.api.DeviceRegistration
import io.github.kaulith.helpdeskanalytics.data.remote.interceptor.siteImageAuthorization
import io.github.kaulith.helpdeskanalytics.domain.repository.AgentRepository
import io.github.kaulith.helpdeskanalytics.domain.repository.AuthRepository
import io.github.kaulith.helpdeskanalytics.domain.repository.ReportDataRepository
import io.github.kaulith.helpdeskanalytics.domain.repository.ReportRepository
import io.github.kaulith.helpdeskanalytics.domain.repository.TeamRepository
import io.github.kaulith.helpdeskanalytics.domain.repository.TicketRepository
import io.github.kaulith.helpdeskanalytics.util.Constants
import io.ktor.client.HttpClient
import io.ktor.client.engine.darwin.Darwin
import org.koin.core.component.KoinComponent
import org.koin.core.component.get
import org.koin.core.context.loadKoinModules
import org.koin.core.context.startKoin
import org.koin.core.context.unloadKoinModules
import org.koin.dsl.module

// Push waits for the Apple Developer Program; until then the device registers nowhere.
private object NoDeviceRegistration : DeviceRegistration {
    override suspend fun unregisterCurrentDevice() = Unit
    override fun registerNow() = Unit
}

private val platformModule = module {
    single { ProfileStore(UserDefaultsProfileStorage()) }
    single<CredentialsManager> { KeychainCredentialsManager(get()) }
    single { PreferencesManager(createPreferencesDataStore(), get()) }
    single<DeviceRegistration> { NoDeviceRegistration }
    single {
        HttpClient(Darwin) {
            expectSuccess = true
            engine {
                configureSession {
                    HTTPMaximumConnectionsPerHost = Constants.MAX_REQUESTS_PER_HOST.toLong()
                }
                configureRequest {
                    setTimeoutInterval(Constants.NETWORK_TIMEOUT / 1000.0)
                }
            }
        }
    }
}

private val databaseModule = module {
    single { appDatabase(get<ProfileStore>().activeProfileId()) }
    single { get<AppDatabase>().ticketDao() }
    single { get<AppDatabase>().userDao() }
    single { get<AppDatabase>().commentDao() }
    single { get<AppDatabase>().agentDao() }
    single { get<AppDatabase>().teamDao() }
    single { get<AppDatabase>().reportTemplateDao() }
}

private val profileModules = listOf(databaseModule, repositoryModule)

private fun reloadProfileModules() {
    unloadKoinModules(profileModules)
    loadKoinModules(profileModules)
}

/** Starts the shared layer; call once, at app launch, before any [Repositories] access. */
object KoinIos {
    fun start() {
        val koin = startKoin {
            modules(listOf(platformModule, apiModule) + profileModules)
        }.koin
        koin.get<ProfileStore>().onActiveProfileChanged = ::reloadProfileModules
    }
}

/** What the SwiftUI layer reads and writes through; each read follows the profile in use. */
object Repositories : KoinComponent {
    val tickets: TicketRepository get() = get()
    val agents: AgentRepository get() = get()
    val teams: TeamRepository get() = get()
    val auth: AuthRepository get() = get()
    val reports: ReportRepository get() = get()
    val reportData: ReportDataRepository get() = get()
    val preferences: PreferencesManager get() = get()
    val credentials: CredentialsManager get() = get()

    fun imageAuthorization(url: String): String? = siteImageAuthorization(url, get(), credentials)
}
