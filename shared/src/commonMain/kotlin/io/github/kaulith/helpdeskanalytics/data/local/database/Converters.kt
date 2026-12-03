package io.github.kaulith.helpdeskanalytics.data.local.database

import androidx.room.TypeConverter
import io.github.kaulith.helpdeskanalytics.domain.model.Priority
import io.github.kaulith.helpdeskanalytics.domain.model.Status
import io.github.kaulith.helpdeskanalytics.data.remote.frappeJson
import kotlin.time.Instant

class Converters {

    @TypeConverter
    fun fromInstant(value: Instant?): Long? = value?.toEpochMilliseconds()

    @TypeConverter
    fun toInstant(value: Long?): Instant? = value?.let { Instant.fromEpochMilliseconds(it) }

    @TypeConverter
    fun fromStringList(value: List<String>?): String = frappeJson.encodeToString(value ?: emptyList<String>())

    @TypeConverter
    fun toStringList(value: String?): List<String> {
        if (value.isNullOrBlank() || value == "[]") return emptyList()
        return frappeJson.decodeFromString<List<String>?>(value) ?: emptyList()
    }

    @TypeConverter
    fun fromStatus(value: Status): String = value.value

    @TypeConverter
    fun toStatus(value: String): Status = Status.fromValue(value)

    @TypeConverter
    fun fromPriority(value: Priority): String = value.value

    @TypeConverter
    fun toPriority(value: String): Priority = Priority.fromValue(value)
}
