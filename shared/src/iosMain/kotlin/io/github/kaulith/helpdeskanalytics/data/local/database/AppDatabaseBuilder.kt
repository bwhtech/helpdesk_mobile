package io.github.kaulith.helpdeskanalytics.data.local.database

import androidx.room.Room
import androidx.sqlite.driver.bundled.BundledSQLiteDriver
import io.github.kaulith.helpdeskanalytics.data.local.appStoragePath
import io.github.kaulith.helpdeskanalytics.data.local.profiles.ProfileStore
import io.github.kaulith.helpdeskanalytics.util.Constants
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.IO

/** The database of a profile; signed out, there is no profile to keep one for. */
fun appDatabase(profileId: String?): AppDatabase {
    val builder = if (profileId == null) {
        Room.inMemoryDatabaseBuilder<AppDatabase>()
    } else {
        Room.databaseBuilder<AppDatabase>(
            appStoragePath(ProfileStore.storageName(Constants.DATABASE_NAME, profileId))
        )
    }
    return builder
        .addMigrations(*ALL_MIGRATIONS)
        .setDriver(BundledSQLiteDriver())
        .setQueryCoroutineContext(Dispatchers.IO)
        .build()
}
