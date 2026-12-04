package io.github.kaulith.helpdeskanalytics.data.local.profiles

import io.github.kaulith.helpdeskanalytics.data.local.appStoragePath
import io.github.kaulith.helpdeskanalytics.util.Constants
import kotlinx.cinterop.ExperimentalForeignApi
import platform.Foundation.NSFileManager
import platform.Foundation.NSUserDefaults

class UserDefaultsProfileStorage : ProfileStorage {

    private val defaults = NSUserDefaults(suiteName = Constants.PROFILES_PREFERENCES_NAME)

    override fun getString(key: String): String? = defaults.stringForKey(key)

    override fun putStrings(values: Map<String, String?>) {
        values.forEach { (key, value) ->
            if (value != null) defaults.setObject(value, key) else defaults.removeObjectForKey(key)
        }
    }

    @OptIn(ExperimentalForeignApi::class)
    override fun deleteDatabase(name: String) {
        listOf("", "-wal", "-shm", "-journal", ".lck").forEach { suffix ->
            NSFileManager.defaultManager.removeItemAtPath(appStoragePath(name + suffix), null)
        }
    }
}
