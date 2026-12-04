package io.github.kaulith.helpdeskanalytics.data.local.profiles

import io.github.kaulith.helpdeskanalytics.data.local.appStoragePath
import kotlinx.cinterop.ExperimentalForeignApi
import platform.Foundation.NSFileManager
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class UserDefaultsProfileStorageTest {

    @Test
    fun `the profile in use survives a new storage and goes with its removal`() {
        ProfileStore(UserDefaultsProfileStorage()).activate("8d3f6a2e")

        val reopened = ProfileStore(UserDefaultsProfileStorage())
        assertEquals("8d3f6a2e", reopened.activeProfileId())

        reopened.remove("8d3f6a2e")
        assertNull(ProfileStore(UserDefaultsProfileStorage()).activeProfileId())
    }

    @OptIn(ExperimentalForeignApi::class)
    @Test
    fun `deleting a database removes its file and the sqlite side files`() {
        val paths = listOf("", "-wal", "-shm", "-journal", ".lck").map { appStoragePath("helpdesk_analytics_db_8d3f6a2e$it") }
        paths.forEach { NSFileManager.defaultManager.createFileAtPath(it, null, null) }

        UserDefaultsProfileStorage().deleteDatabase("helpdesk_analytics_db_8d3f6a2e")

        assertTrue(paths.none { NSFileManager.defaultManager.fileExistsAtPath(it) })
    }
}
