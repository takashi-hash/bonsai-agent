import AgentCore
import Foundation

/// Engine-only speed: prompt reading and writing by prompt length.
enum EngineRun {
    static func run(_ host: ModelHost) async throws {
        print("== raw engine ==")
        print("prompt_tok  prefill_s  prefill_tok/s  gen_tok  decode_s  decode_tok/s  peak_mem")
        let results = try await EngineBenchmark(host: host).measure(
            text: MemoText.make(sentences: 900), promptLengths: [512, 2048, 6000, 12000], decodeTokens: 128)
        for m in results {
            print(
                String(
                    format: "%10d  %9.2f  %13.1f  %7d  %8.2f  %12.1f  %@",
                    m.promptTokens, m.promptSeconds, m.promptTokensPerSecond,
                    m.generatedTokens, m.generateSeconds, m.generateTokensPerSecond,
                    Formatting.gigabytes(m.peakMemoryBytes)))
        }
    }
}
