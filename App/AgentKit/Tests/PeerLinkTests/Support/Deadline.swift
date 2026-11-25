import Foundation

/// Runs `operation`, failing instead of hanging when it takes longer than `seconds`.
func withDeadline<Value: Sendable>(
    _ seconds: Double = 10, _ operation: @escaping @Sendable () async throws -> Value
) async throws -> Value {
    try await withThrowingTaskGroup(of: Value.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(for: .seconds(seconds))
            throw DeadlinePassed()
        }
        defer { group.cancelAll() }
        return try await group.next()!
    }
}

struct DeadlinePassed: Error {}
