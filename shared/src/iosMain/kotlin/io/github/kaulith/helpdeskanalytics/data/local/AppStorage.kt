package io.github.kaulith.helpdeskanalytics.data.local

import kotlinx.cinterop.ExperimentalForeignApi
import platform.Foundation.NSApplicationSupportDirectory
import platform.Foundation.NSFileManager
import platform.Foundation.NSURLIsExcludedFromBackupKey
import platform.Foundation.NSUserDomainMask

/**
 * Where a file the app keeps for itself lives: Application Support, kept out of the user's
 * Files and, like the Android app's data, out of backups.
 */
@OptIn(ExperimentalForeignApi::class)
internal fun appStoragePath(fileName: String): String {
    val directory = NSFileManager.defaultManager.URLForDirectory(
        directory = NSApplicationSupportDirectory,
        inDomain = NSUserDomainMask,
        appropriateForURL = null,
        create = true,
        error = null
    )
    directory?.setResourceValue(true, forKey = NSURLIsExcludedFromBackupKey, error = null)
    return requireNotNull(directory?.path) + "/" + fileName
}
