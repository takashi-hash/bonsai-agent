// Speed check through the same AgentCore API the app uses.
//
//   BonsaiBench chat [modelDir]   per-turn latency, KV reuse, tool calls
//   BonsaiBench raw  [modelDir]   engine only: prompt reading / writing speed by prompt length
//                                 (BENCH_PROMPT_LENGTHS=2048,8192,16384,32768 to pick the lengths)

import AgentCore
import Foundation

let arguments = CommandLine.arguments
let mode = arguments.count > 1 ? arguments[1] : "chat"
var config = AgentConfig(temperature: 0)  // greedy, so runs are comparable
if arguments.count > 2 { config.modelDirectory = URL(fileURLWithPath: arguments[2]) }
let host = ModelHost(config: config)
// Checked before the model is loaded (that takes half a minute).
let run: (ModelHost) async throws -> Void
switch mode {
case "chat": run = ChatBenchmark.run
case "raw": run = EngineRun.run
default:
    print("usage: BonsaiBench [chat|raw] [modelDir]")
    exit(2)
}

do {
    let start = Date()
    try await host.load()
    print("load + warm-up: \(Formatting.seconds(Date().timeIntervalSince(start)))   memory: \(Formatting.memory())")
    try await run(host)
} catch {
    print("ERROR: \(error)")
    exit(1)
}
