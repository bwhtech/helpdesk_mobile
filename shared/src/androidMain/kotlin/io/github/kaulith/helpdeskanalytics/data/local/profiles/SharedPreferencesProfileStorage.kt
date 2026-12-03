package io.github.kaulith.helpdeskanalytics.data.local.profiles

import android.content.Context
import io.github.kaulith.helpdeskanalytics.util.Constants

fun ProfileStore(context: Context): ProfileStore = ProfileStore(SharedPreferencesProfileStorage(context))

class SharedPreferencesProfileStorage(private val context: Context) : ProfileStorage {

    private val prefs =
        context.getSharedPreferences(Constants.PROFILES_PREFERENCES_NAME, Context.MODE_PRIVATE)

    override fun getString(key: String): String? = prefs.getString(key, null)

    override fun putStrings(values: Map<String, String?>) {
        prefs.edit().apply {
            values.forEach { (key, value) -> if (value != null) putString(key, value) else remove(key) }
        }.apply()
    }

    override fun deleteDatabase(name: String) {
        context.deleteDatabase(name)
    }
}
