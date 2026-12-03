package io.github.kaulith.helpdeskanalytics.data.repository

import io.github.kaulith.helpdeskanalytics.data.local.database.dao.ReportTemplateDao
import io.github.kaulith.helpdeskanalytics.data.local.database.entities.ReportTemplateEntity
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportConfig
import io.github.kaulith.helpdeskanalytics.domain.model.report.ReportTemplate
import io.github.kaulith.helpdeskanalytics.domain.model.report.fromTemplateJson
import io.github.kaulith.helpdeskanalytics.domain.model.report.toTemplateJson
import io.github.kaulith.helpdeskanalytics.domain.repository.ReportRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import kotlin.time.Clock

class ReportTemplateRepositoryImpl(
    private val dao: ReportTemplateDao
) : ReportRepository {

    override fun observeTemplates(): Flow<List<ReportTemplate>> =
        dao.observeAll().map { list -> list.map { it.toDomain() } }

    override suspend fun getTemplate(id: Long): ReportTemplate? =
        dao.getById(id)?.toDomain()

    override suspend fun saveTemplate(name: String, config: ReportConfig, id: Long?): Long {
        val entity = ReportTemplateEntity(
            id = id ?: 0,
            name = name,
            configJson = config.toTemplateJson(),
            updatedAt = Clock.System.now()
        )
        return if (id != null && id > 0) {
            dao.update(entity)
            id
        } else {
            dao.insert(entity)
        }
    }

    override suspend fun deleteTemplate(id: Long) = dao.delete(id)

    private fun ReportTemplateEntity.toDomain(): ReportTemplate {
        val config = runCatching { ReportConfig.fromTemplateJson(configJson) }.getOrNull()
        return ReportTemplate(id = id, name = name, config = config, updatedAt = updatedAt)
    }
}
