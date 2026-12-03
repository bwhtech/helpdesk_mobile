package io.github.kaulith.helpdeskanalytics.data.local.profiles

import io.github.kaulith.helpdeskanalytics.util.Constants

/** The helpdesk sites the app holds a profile for, and which of them is in use. */
class ProfileStore(private val storage: ProfileStorage) {

    /** Called once another profile, or none, has become the one in use. */
    var onActiveProfileChanged: () -> Unit = {}

    fun profileIds(): List<String> =
        storage.getString(KEY_PROFILE_IDS)?.split(SEPARATOR).orEmpty()

    fun activeProfileId(): String? = storage.getString(KEY_ACTIVE_PROFILE)

    /** Puts a profile in use, adding it when it is not a known one yet. */
    fun activate(profileId: String) {
        val previous = activeProfileId()
        storage.putStrings(
            mapOf(
                KEY_PROFILE_IDS to (profileIds() + profileId).distinct().joinToString(SEPARATOR),
                KEY_ACTIVE_PROFILE to profileId
            )
        )
        if (profileId != previous) onActiveProfileChanged()
    }

    /** Takes the database of the profile with it. One that was in use hands over to the first left. */
    fun remove(profileId: String) {
        storage.deleteDatabase(storageName(Constants.DATABASE_NAME, profileId))
        val remaining = profileIds() - profileId
        val previous = activeProfileId()
        val active = previous.takeIf { it != profileId } ?: remaining.firstOrNull()
        storage.putStrings(
            mapOf(
                KEY_PROFILE_IDS to remaining.takeIf { it.isNotEmpty() }?.joinToString(SEPARATOR),
                KEY_ACTIVE_PROFILE to active
            )
        )
        if (active != previous) onActiveProfileChanged()
    }

    companion object {
        /** What the app stored before it had profiles; it keeps the names it had then. */
        const val FIRST_PROFILE_ID = "default"

        private const val KEY_PROFILE_IDS = "profile_ids"
        private const val KEY_ACTIVE_PROFILE = "active_profile"
        private const val SEPARATOR = ","

        /** The name a file, database or preference of a profile is stored under. */
        fun storageName(name: String, profileId: String): String =
            if (profileId == FIRST_PROFILE_ID) name else "${name}_$profileId"
    }
}

/** Where the platform keeps the profile list, and drops the database of a removed profile. */
interface ProfileStorage {
    fun getString(key: String): String?

    /** Writes every value together; a null one removes its key. */
    fun putStrings(values: Map<String, String?>)

    fun deleteDatabase(name: String)
}
