package io.github.kaulith.helpdeskanalytics.data.local.database

import android.app.Application
import androidx.room.Room
import androidx.room.testing.MigrationTestHelper
import androidx.test.core.app.ApplicationProvider
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class)
class SchemaIdentityTest {

    @get:Rule
    val helper = MigrationTestHelper(
        InstrumentationRegistry.getInstrumentation(),
        AppDatabase::class.java
    )

    @Test
    fun `a version 6 database from the released app opens as it is`() {
        val name = "released-v6"
        helper.createDatabase(name, RELEASED_VERSION).use { db ->
            db.query("SELECT identity_hash FROM room_master_table").use { cursor ->
                cursor.moveToFirst()
                assertEquals(RELEASED_IDENTITY_HASH, cursor.getString(0))
            }
        }

        val database = Room.databaseBuilder(
            ApplicationProvider.getApplicationContext<Application>(),
            AppDatabase::class.java,
            name
        ).build()
        database.openHelper.writableDatabase
        database.close()
    }

    private companion object {
        const val RELEASED_VERSION = 6
        const val RELEASED_IDENTITY_HASH = "74cd823cb8666d2d14361d1b34dfc242"
    }
}
