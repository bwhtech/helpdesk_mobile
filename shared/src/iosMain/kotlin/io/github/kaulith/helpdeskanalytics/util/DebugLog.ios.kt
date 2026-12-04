package io.github.kaulith.helpdeskanalytics.util

import platform.Foundation.NSLog

actual fun debugLog(tag: String, message: String, error: Throwable) {
    NSLog("%@: %@: %@", tag, message, error.toString())
}
