import FileTools
import ToolKit

/// Arguments as the model would pass them.
func args(_ values: [String: ToolArguments.Value]) -> ToolArguments {
    ToolArguments(values)
}

/// The FileToolError the work throws, or nil when it succeeds.
func fileError<T>(_ work: () async throws -> T) async -> FileToolError? {
    do {
        _ = try await work()
        return nil
    } catch let error as FileToolError {
        return error
    } catch {
        return nil
    }
}
