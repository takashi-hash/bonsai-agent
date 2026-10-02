import Foundation

/// Runs one program with its arguments (never through a shell) and collects what it wrote. The
/// program is stopped when it takes longer than allowed or the task is cancelled: asked first
/// (SIGTERM), killed a second later.
public enum CommandRunner {
    /// - Returns: the exit status with everything the program wrote to its standard output and error.
    /// - Throws: `CommandToolError.timedOut` after `timeout` seconds, `CancellationError` when the
    ///   task was cancelled, or the error `Process` gives when the program cannot be started.
    public static func run(
        program: URL, arguments: [String], currentDirectory: URL, timeout: Int
    ) async throws -> (status: Int32, stdout: String, stderr: String) {
        let process = Process()
        process.executableURL = program
        process.arguments = arguments
        process.currentDirectoryURL = currentDirectory
        // Its input ends at once, so a program that waits for input does not wait for us.
        process.standardInput = FileHandle.nullDevice
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        try process.run()
        // Both pipes are drained while the program runs: a pipe holds 64 KB, and a program that
        // filled one would wait for us while we wait for it.
        async let stdout = text(from: output.fileHandleForReading)
        async let stderr = text(from: errors.fileHandleForReading)
        let timer = Task {
            try await Task.sleep(for: .seconds(timeout))
            stop(process)
        }
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    process.waitUntilExit()
                    continuation.resume()
                }
            }
        } onCancel: {
            stop(process)
        }
        timer.cancel()
        let result = (status: process.terminationStatus, stdout: await stdout, stderr: await stderr)
        try Task.checkCancellation()
        // The timer got through its sleep only when the program was still there at the deadline.
        if case .success = await timer.result { throw CommandToolError.timedOut(seconds: timeout) }
        return result
    }

    /// Everything the program writes to one pipe, read on a thread of its own until the pipe closes.
    private static func text(from handle: FileHandle) async -> String {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: String(decoding: handle.readDataToEndOfFile(), as: UTF8.self))
            }
        }
    }

    /// Asks the program to stop; kills it if it is still there a second later.
    private static func stop(_ process: Process) {
        guard process.isRunning else { return }
        process.terminate()
        DispatchQueue.global().asyncAfter(deadline: .now() + 1) {
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
    }
}
