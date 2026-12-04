import Foundation
import Observation
@preconcurrency import Shared

@Observable
@MainActor
final class AgentSwitcherViewModel {
    private(set) var activeAgent: Agent?
    private(set) var agents: [Agent] = []
    private(set) var isLoadingAgents = false
    private(set) var isSwitchingAgent = false
    var isVisible = false
    var agentSwitchError: String?
    var writeKeyPromptAgent: Agent?

    private let agentRepository: any AgentRepository

    init(agentRepository: any AgentRepository) {
        self.agentRepository = agentRepository
    }

    func observeActiveAgent() async {
        for await agent in agentRepository.getActiveAgent() {
            activeAgent = agent
        }
    }

    func loadAgents() async {
        isLoadingAgents = true
        for await result in agentRepository.getAgents() {
            switch onEnum(of: result) {
            case let .success(success):
                agents = success.data as? [Agent] ?? []
                isLoadingAgents = false
            case .error:
                isLoadingAgents = false
            case .loading:
                break
            }
        }
    }

    func show() {
        isVisible = true
    }

    func setActiveAgent(_ agent: Agent?) async {
        if let agent, (try? await agentRepository.needsWriteKey(agent: agent))?.boolValue == true {
            writeKeyPromptAgent = agent
            return
        }
        await activate(agent, provisionWriteKey: false)
    }

    // Selects the agent the write-key prompt is asking about, minting their key.
    func confirmWriteKey() async {
        guard let agent = writeKeyPromptAgent else { return }
        writeKeyPromptAgent = nil
        await activate(agent, provisionWriteKey: true)
    }

    // Selects that agent for reading only, leaving their API secret alone.
    func skipWriteKey() async {
        guard let agent = writeKeyPromptAgent else { return }
        writeKeyPromptAgent = nil
        await activate(agent, provisionWriteKey: false)
    }

    private func activate(_ agent: Agent?, provisionWriteKey: Bool) async {
        isSwitchingAgent = true
        agentSwitchError = nil
        let result = try? await agentRepository.setActiveAgent(agent: agent, provisionWriteKey: provisionWriteKey)
        isSwitchingAgent = false
        if let result, case let .error(failure) = onEnum(of: result) {
            agentSwitchError = failure.exception.message ?? "Couldn't switch agent"
        }
    }
}
