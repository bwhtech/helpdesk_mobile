package io.github.kaulith.helpdeskanalytics.di

import io.github.kaulith.helpdeskanalytics.data.local.credentials.KeychainCredentialsManager
import io.github.kaulith.helpdeskanalytics.data.local.preferences.PreferencesManager
import io.github.kaulith.helpdeskanalytics.data.repository.FrappeAgentRepository
import io.github.kaulith.helpdeskanalytics.data.repository.FrappeAuthRepository
import io.github.kaulith.helpdeskanalytics.data.repository.FrappeReportDataRepository
import io.github.kaulith.helpdeskanalytics.data.repository.FrappeTeamRepository
import io.github.kaulith.helpdeskanalytics.data.repository.FrappeTicketRepository
import io.github.kaulith.helpdeskanalytics.data.repository.ReportTemplateRepositoryImpl
import org.koin.core.context.stopKoin
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertIs

class KoinIosTest {

    @AfterTest
    fun stop() = stopKoin()

    @Test
    fun `every repositories accessor resolves from the ios graph`() {
        KoinIos.start()

        assertIs<FrappeTicketRepository>(Repositories.tickets)
        assertIs<FrappeAgentRepository>(Repositories.agents)
        assertIs<FrappeTeamRepository>(Repositories.teams)
        assertIs<FrappeAuthRepository>(Repositories.auth)
        assertIs<ReportTemplateRepositoryImpl>(Repositories.reports)
        assertIs<FrappeReportDataRepository>(Repositories.reportData)
        assertIs<PreferencesManager>(Repositories.preferences)
        assertIs<KeychainCredentialsManager>(Repositories.credentials)
    }
}
