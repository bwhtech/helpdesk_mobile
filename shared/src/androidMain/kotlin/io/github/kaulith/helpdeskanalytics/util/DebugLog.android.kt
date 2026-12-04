package io.github.kaulith.helpdeskanalytics.util

import android.util.Log

actual fun debugLog(tag: String, message: String, error: Throwable) {
    Log.d(tag, message, error)
}
