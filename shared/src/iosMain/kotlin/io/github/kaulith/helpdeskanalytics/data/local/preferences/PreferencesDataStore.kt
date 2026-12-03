package io.github.kaulith.helpdeskanalytics.data.local.preferences

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import io.github.kaulith.helpdeskanalytics.data.local.appStoragePath
import io.github.kaulith.helpdeskanalytics.util.Constants
import okio.Path.Companion.toPath

/** One per process: DataStore refuses two instances on the same file. */
fun createPreferencesDataStore(): DataStore<Preferences> =
    PreferenceDataStoreFactory.createWithPath {
        appStoragePath("${Constants.PREFERENCES_DATASTORE_NAME}.preferences_pb").toPath()
    }
