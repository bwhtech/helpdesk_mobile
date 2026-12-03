package io.github.kaulith.helpdeskanalytics.data.remote

import kotlinx.serialization.json.Json

/**
 * Reads the way Gson did: unknown keys and absent nullable fields pass, a quoted
 * number fills a numeric field and a bare number a string one. Writes every
 * default and leaves nulls out, as Gson's request bodies did.
 */
val frappeJson = Json {
    ignoreUnknownKeys = true
    explicitNulls = false
    encodeDefaults = true
    isLenient = true
    coerceInputValues = true
}
