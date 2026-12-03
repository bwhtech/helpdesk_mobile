import Foundation
@preconcurrency import Shared

// A Kotlin Flow that stays open and re-emits on send, like a Room query flow, so stubs can show writes.
final class StubLiveFlow: NSObject, Kotlinx_coroutines_coreFlow, @unchecked Sendable {
    private struct Emission: @unchecked Sendable {
        let value: Any?
    }

    private let lock = NSLock()
    private var value: Any?
    private var subscribers: [UUID: AsyncStream<Emission>.Continuation] = [:]

    init(_ value: Any?) {
        self.value = value
    }

    func send(_ newValue: Any?) {
        let targets = lock.withLock {
            value = newValue
            return Array(subscribers.values)
        }
        for target in targets {
            target.yield(Emission(value: newValue))
        }
    }

    func __collect(collector: any Kotlinx_coroutines_coreFlowCollector) async throws {
        let (stream, continuation) = AsyncStream.makeStream(of: Emission.self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        let current = lock.withLock {
            subscribers[id] = continuation
            return value
        }
        defer { _ = lock.withLock { subscribers.removeValue(forKey: id) } }
        continuation.yield(Emission(value: current))
        for await emission in stream {
            try await collector.emit(value: emission.value)
        }
    }
}

func stubLiveFlow<T>(_ flow: StubLiveFlow) -> SkieSwiftFlow<T> {
    SkieSwiftFlow._unconditionallyBridgeFromObjectiveC(SkieKotlinFlow<AnyObject>(flow))
}
