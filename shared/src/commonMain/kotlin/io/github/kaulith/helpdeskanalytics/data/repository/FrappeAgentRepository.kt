package io.github.kaulith.helpdeskanalytics.data.repository

import io.github.kaulith.helpdeskanalytics.data.local.database.dao.AgentDao
import io.github.kaulith.helpdeskanalytics.data.local.database.dao.UserDao
import io.github.kaulith.helpdeskanalytics.data.local.preferences.PreferencesManager
import io.github.kaulith.helpdeskanalytics.data.mapper.toDomain
import io.github.kaulith.helpdeskanalytics.data.mapper.toEntity
import io.github.kaulith.helpdeskanalytics.data.remote.api.AgentSessionManager
import io.github.kaulith.helpdeskanalytics.data.remote.api.ApiServiceProvider
import io.github.kaulith.helpdeskanalytics.domain.model.Agent
import io.github.kaulith.helpdeskanalytics.domain.repository.AgentRepository
import io.github.kaulith.helpdeskanalytics.util.Result
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.last
import kotlinx.coroutines.flow.map

class FrappeAgentRepository(
    private val apiServiceProvider: ApiServiceProvider,
    private val agentDao: AgentDao,
    private val preferencesManager: PreferencesManager,
    private val agentSessionManager: AgentSessionManager,
    private val userDao: UserDao
) : AgentRepository {

    override fun getAgents(): Flow<Result<List<Agent>>> = flow {
        emit(Result.Loading)

        val cached = agentDao.getAllAgents().first()
        if (cached.isNotEmpty()) {
            emit(Result.Success(cached.map { it.toDomain() }))
        }

        try {
            val service = apiServiceProvider.getService()
            val response = service.getAgents()
            val agents = response.data.map { it.toDomain() }
            agentDao.deleteAll()
            agentDao.insertAll(agents.map { it.toEntity() })
            emit(Result.Success(agents))
        } catch (e: Exception) {
            if (cached.isEmpty()) {
                emit(Result.Error(e))
            }
        }
    }

    override fun getActiveAgent(): Flow<Agent?> {
        return combine(
            preferencesManager.activeAgentEmail,
            preferencesManager.activeAgentName
        ) { email, name ->
            if (email != null && name != null) {
                Agent(email = email, name = name)
            } else {
                null
            }
        }.distinctUntilChanged()
    }

    // Roles not cached yet still offer the key; a refused mint is reported either way.
    override suspend fun needsWriteKey(agent: Agent): Boolean =
        agentSessionManager.needsWriteKey(agent.email) &&
            userDao.getCurrentUser().first()?.roles?.contains("System Manager") != false

    override suspend fun setActiveAgent(agent: Agent?, provisionWriteKey: Boolean): Result<Unit> {
        val activated = if (agent != null) {
            agentSessionManager.activate(agent.email, provisionWriteKey)
        } else {
            agentSessionManager.deactivate()
            Result.Success(Unit)
        }
        preferencesManager.setActiveAgent(agent?.email, agent?.name)
        return activated
    }

    override suspend fun selectLoginUserAsAgent() {
        val email = preferencesManager.loggedInUserEmail.first() ?: return
        val agents = (getAgents().last() as? Result.Success)?.data ?: return
        agents.find { it.email.equals(email, ignoreCase = true) }?.let { setActiveAgent(it) }
    }
}
