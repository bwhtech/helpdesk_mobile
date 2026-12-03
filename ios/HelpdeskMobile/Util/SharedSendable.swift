@preconcurrency import Shared

// Shared models are immutable Kotlin data classes; Kotlin/Native lets them cross threads freely.
extension Ticket: @retroactive @unchecked Sendable {}
extension TicketMetrics: @retroactive @unchecked Sendable {}
extension Agent: @retroactive @unchecked Sendable {}
extension ReportConfig: @retroactive @unchecked Sendable {}
extension ReportResult: @retroactive @unchecked Sendable {}
