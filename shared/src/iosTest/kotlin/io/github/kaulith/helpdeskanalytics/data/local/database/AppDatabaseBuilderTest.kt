package io.github.kaulith.helpdeskanalytics.data.local.database

import androidx.room.useReaderConnection
import io.github.kaulith.helpdeskanalytics.data.local.profiles.UserDefaultsProfileStorage
import kotlinx.coroutines.test.runTest
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals

class AppDatabaseBuilderTest {

    @AfterTest
    fun deleteDatabase() = UserDefaultsProfileStorage().deleteDatabase("helpdesk_analytics_db_8d3f6a2e")

    @Test
    fun `a profile database opens at version 6 with the released schema`() = runTest {
        val database = appDatabase("8d3f6a2e")

        val (version, identityHash) = database.useReaderConnection { connection ->
            connection.usePrepared("PRAGMA user_version") { it.step(); it.getLong(0) } to
                connection.usePrepared("SELECT identity_hash FROM room_master_table") { it.step(); it.getText(0) }
        }
        database.close()

        assertEquals(6L, version)
        assertEquals("74cd823cb8666d2d14361d1b34dfc242", identityHash)
    }
}
