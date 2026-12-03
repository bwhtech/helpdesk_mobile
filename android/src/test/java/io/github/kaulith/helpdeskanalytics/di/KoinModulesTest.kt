package io.github.kaulith.helpdeskanalytics.di

import androidx.datastore.core.DataStore
import io.github.kaulith.helpdeskanalytics.data.local.profiles.ProfileStorage
import io.ktor.client.HttpClientConfig
import io.ktor.client.engine.HttpClientEngine
import org.junit.Test
import org.koin.android.test.verify.androidVerify
import org.koin.core.annotation.KoinExperimentalAPI
import org.koin.dsl.module

@OptIn(KoinExperimentalAPI::class)
class KoinModulesTest {

    @Test
    fun `every definition finds its constructor dependencies`() {
        module {
            includes(appModule, networkModule, databaseModule, repositoryModule, viewModelModule)
        }.androidVerify(
            extraTypes = listOf(
                Function0::class,
                DataStore::class,
                ProfileStorage::class,
                HttpClientEngine::class,
                HttpClientConfig::class,
            ),
        )
    }
}
