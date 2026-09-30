import AgentCore
import Agents
import Foundation
import ToolKit

/// What a run measured, recorded next to its numbers so runs can be compared honestly.
enum RunSetup {
    static func runID(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }

    /// One agent's start: how many tokens its conversation starts with, and the most it may.
    struct Start {
        let name: String
        let tokens: Int
        let limit: Int
    }

    /// Measured with the real template and tokenizer (see ModelHost.startTokens).
    static func startTokens(_ setups: [AgentSetup], host: ModelHost) async throws -> [Start] {
        var starts: [Start] = []
        for (index, setup) in setups.enumerated() {
            let tokens = try await host.startTokens(tools: setup.tools, instructions: setup.instructions)
            starts.append(Start(name: setup.name, tokens: tokens, limit: StartBudget.tokens(isParent: index == 0)))
        }
        return starts
    }

    /// - setups: every agent, the parent first (Assistant.setupsForInspection).
    static func describe(config: AgentConfig, options: Options, setups: [AgentSetup], starts: [Start]) -> [String: String] {
        [
            "model": config.modelDirectory.lastPathComponent,
            "thinking": "\(config.thinking)",
            "sampling": "temperature \(config.temperature), topP \(config.topP), topK \(config.topK), maxTokens \(config.maxTokens)",
            "instructions": Assistant.instructions.replacingOccurrences(of: "\n", with: " / "),
            "agents": setups.map { "\($0.name): \($0.tools.map(\.name).joined(separator: ", "))" }.joined(separator: " / "),
            "start tokens": starts.map { "\($0.name) \($0.tokens)" }.joined(separator: ", "),
            "trials": "\(options.trials)",
            "filter": options.filter ?? "-",
            "machine": machine(),
        ]
    }

    static func machine() -> String {
        let memory = ProcessInfo.processInfo.physicalMemory / 1_073_741_824
        return "\(sysctlText("machdep.cpu.brand_string")), \(memory) GB, macOS \(ProcessInfo.processInfo.operatingSystemVersionString)"
    }

    static func sysctlText(_ name: String) -> String {
        var size = 0
        sysctlbyname(name, nil, &size, nil, 0)
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname(name, &buffer, &size, nil, 0)
        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}
