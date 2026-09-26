import AgentCore
import Foundation

/// Engine-only speed: prompt reading and writing by prompt length. The lengths come from
/// BENCH_PROMPT_LENGTHS (comma-separated) when set: how a long conversation slows writing down
/// (2048,8192,16384,32768 took about 15 minutes, most of it reading the 32k prompt).
enum EngineRun {
    static let defaultLengths = [512, 2048, 6000, 12000]

    static func run(_ host: ModelHost) async throws {
        let lengths =
            ProcessInfo.processInfo.environment["BENCH_PROMPT_LENGTHS"]?.split(separator: ",").compactMap { Int($0) }
            ?? defaultLengths
        print("== raw engine ==")
        print("prompt_tok  prefill_s  prefill_tok/s  gen_tok  decode_s  decode_tok/s  peak_mem")
        let results = try await EngineBenchmark(host: host).measure(
            text: MemoText.make(sentences: max(900, (lengths.max() ?? 0) / 10)), promptLengths: lengths, decodeTokens: 128)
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
