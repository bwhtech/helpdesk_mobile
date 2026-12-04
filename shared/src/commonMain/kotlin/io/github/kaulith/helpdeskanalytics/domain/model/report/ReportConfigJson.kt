package io.github.kaulith.helpdeskanalytics.domain.model.report

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject

private val templateJson = Json {
    encodeDefaults = true
    ignoreUnknownKeys = true
    coerceInputValues = true
}

fun ReportConfig.toTemplateJson(): String = templateJson.encodeToString(this)

/**
 * Gson left a null `sortBy` out of the templates it stored, and the constructor
 * default is not null, so an absent key reads as null. Writing defaults keeps a
 * `sortBy` equal to the default from being dropped and read back as null.
 */
fun ReportConfig.Companion.fromTemplateJson(json: String): ReportConfig {
    val stored = templateJson.parseToJsonElement(json).jsonObject
    val withSort = if ("sortBy" in stored) stored else JsonObject(stored + ("sortBy" to JsonNull))
    return templateJson.decodeFromJsonElement(ReportConfig.serializer(), withSort)
}
