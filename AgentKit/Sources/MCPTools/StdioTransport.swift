import Foundation
import Synchronization
import ToolKit

/// An MCP server started as a process and talked to over its standard input and output (the
/// "stdio" transport): one line of JSON per message. The program is found as ProgramPath finds it
/// (a full path, ~/, or a name on the usual paths), never through a shell. A thread of its own
/// reads the output and hands out whole lines however the server chunks them; another keeps the
/// end of what the server writes to its standard error, for the reason when it fails to start.
public final class StdioTransport: MCPTransport, @unchecked Sendable {
    /// How much of the server's standard error is kept (its end, where a crash says why).
    static let keptErrorCharacters = 1_000

    /// The end of the standard error, shared with the thread that reads it.
    private final class ErrorTail: Sendable {
        let text = Mutex("")
        let ended = Mutex(false)
    }

    private let process: Process
    private let pipes: (input: Pipe, output: Pipe, errors: Pipe)
    /// Guards the writes (two messages may be sent at once: a request and a `ping` answer) and says
    /// when the input was closed.
    private let input = Mutex<FileHandle?>(nil)
    private let lines: AsyncStream<Data>
    private let errors = ErrorTail()

    /// Starts the program with `environment` added to the app's own (a server's keys and settings,
    /// from its file). Throws MCPError.cannotStart when there is no such program or it cannot be run.
    public init(command: [String], environment: [String: String] = [:], home: URL = .homeDirectory) throws {
        _ = Self.ignoresBrokenPipes
        guard let (program, arguments) = ProgramPath.resolve(command, home: home) else {
            throw MCPError.cannotStart("プログラムが見つかりません: \(command.first ?? "")")
        }
        let process = Process()
        process.executableURL = program
        process.arguments = arguments
        if !environment.isEmpty {
            process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, given in given }
        }
        let pipes = (input: Pipe(), output: Pipe(), errors: Pipe())
        process.standardInput = pipes.input
        process.standardOutput = pipes.output
        process.standardError = pipes.errors
        do {
            try process.run()
        } catch {
            throw MCPError.cannotStart("\(program): \(error.localizedDescription)")
        }
        self.process = process
        self.pipes = pipes
        self.lines = Self.lines(from: pipes.output.fileHandleForReading.fileDescriptor)
        input.withLock { $0 = pipes.input.fileHandleForWriting }
        Self.keep(errors, from: pipes.errors.fileHandleForReading.fileDescriptor)
    }

    deinit {
        close()
    }

    public func send(_ line: Data) async throws {
        try input.withLock { handle in
            guard let handle else { throw MCPError.disconnected("閉じています") }
            do {
                try handle.write(contentsOf: line + Data([UInt8(ascii: "\n")]))
            } catch {
                throw MCPError.disconnected("書き込めません: \(error.localizedDescription)")
            }
        }
    }

    public func receive() async throws -> Data? {
        // One reader at a time (the client's loop); every iterator draws from the same lines.
        var iterator = lines.makeAsyncIterator()
        return await iterator.next()
    }

    /// Closes the server's input (a well-behaved server ends at that) and ends its process.
    public func close() {
        input.withLock { handle in
            try? handle?.close()
            handle = nil
        }
        if process.isRunning { process.terminate() }
    }

    /// The end of what the server wrote to its standard error, for the message when it failed.
    /// After the process ended, waits shortly for the last of it to be read.
    public func errorOutput() async -> String {
        for _ in 0..<30 where !process.isRunning && !errors.ended.withLock({ $0 }) {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return errors.text.withLock { $0 }
    }

    /// Writing to a server that already ended must fail with an error, not end the app with
    /// SIGPIPE (the default). Set once for the process.
    private static let ignoresBrokenPipes: Void = {
        signal(SIGPIPE, SIG_IGN)
    }()

    /// The lines the descriptor delivers, read on a thread of its own; ends when the descriptor does.
    private static func lines(from descriptor: Int32) -> AsyncStream<Data> {
        let (stream, continuation) = AsyncStream.makeStream(of: Data.self)
        let thread = Thread {
            var pending = Data()
            read(descriptor) { chunk in
                pending.append(chunk)
                while let newline = pending.firstIndex(of: UInt8(ascii: "\n")) {
                    var line = pending.subdata(in: pending.startIndex..<newline)
                    if line.last == UInt8(ascii: "\r") { line.removeLast() }
                    continuation.yield(line)
                    pending = pending.subdata(in: (newline + 1)..<pending.endIndex)
                }
            }
            if !pending.isEmpty { continuation.yield(pending) }
            continuation.finish()
        }
        thread.name = "MCP server output"
        thread.start()
        return stream
    }

    private static func keep(_ tail: ErrorTail, from descriptor: Int32) {
        let thread = Thread {
            read(descriptor) { chunk in
                let text = String(decoding: chunk, as: UTF8.self)
                tail.text.withLock { $0 = String(($0 + text).suffix(keptErrorCharacters)) }
            }
            tail.ended.withLock { $0 = true }
        }
        thread.name = "MCP server errors"
        thread.start()
    }

    /// Reads the descriptor to its end, handing over each chunk as it comes. Blocks, so it runs on
    /// a thread of its own; plain `read` so that closing the other side simply ends it.
    private static func read(_ descriptor: Int32, _ chunk: (Data) -> Void) {
        var buffer = [UInt8](repeating: 0, count: 65_536)
        while true {
            let count = Darwin.read(descriptor, &buffer, buffer.count)
            if count > 0 {
                chunk(Data(buffer[0..<count]))
            } else if count == 0 || errno != EINTR {
                return
            }
        }
    }
}
