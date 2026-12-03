import Foundation
@preconcurrency import Shared

// A finite Kotlin Flow built in Swift, so stubs can return what the shared repositories return.
final class StubFlow: NSObject, Kotlinx_coroutines_coreFlow, @unchecked Sendable {
    private let values: [Any?]

    init(_ values: [Any?]) {
        self.values = values
    }

    func __collect(collector: any Kotlinx_coroutines_coreFlowCollector) async throws {
        for value in values {
            try await collector.emit(value: value)
        }
    }
}

func stubFlow<T: AnyObject>(_ values: T...) -> SkieSwiftFlow<T> {
    SkieSwiftFlow._unconditionallyBridgeFromObjectiveC(SkieKotlinFlow<AnyObject>(StubFlow(values)))
}

func stubOptionalFlow<T: AnyObject>(_ values: T?...) -> SkieSwiftOptionalFlow<T> {
    SkieSwiftOptionalFlow._unconditionallyBridgeFromObjectiveC(SkieKotlinOptionalFlow<AnyObject>(StubFlow(values)))
}

// Kotlin types Loading and Error as Result<Nothing>; Objective-C generics are erased, so the cast always holds.
func stubLoading<T>() -> Shared.Result<T> {
    ResultLoading.shared as Any as! Shared.Result<T>
}

func stubError<T>(_ message: String) -> Shared.Result<T> {
    ResultError(exception: KotlinException(message: message)) as Any as! Shared.Result<T>
}
