package io.github.kaulith.helpdeskanalytics.data.local.preferences

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.preferencesDataStore
import io.github.kaulith.helpdeskanalytics.data.local.profiles.ProfileStore
import io.github.kaulith.helpdeskanalytics.util.Constants

private val Context.dataStore: DataStore<Preferences> by preferencesDataStore(name = Constants.PREFERENCES_DATASTORE_NAME)

fun PreferencesManager(context: Context, profileStore: ProfileStore): PreferencesManager =
    PreferencesManager(context.dataStore, profileStore)
