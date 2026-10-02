import MLX
import MLXLMCommon

/// Raw engine speed for BonsaiBench: how fast the model reads a prompt and writes tokens,
/// without chat templates or tools.
public struct EngineBenchmark: Sendable {
    let host: ModelHost

    public init(host: ModelHost) {
        self.host = host
    }

    /// Reads the first `length` tokens of `text`, then writes `decodeTokens` tokens, for each length.
    public func measure(text: String, promptLengths: [Int], decodeTokens: Int) async throws -> [EngineMeasurement] {
        let container = try await host.loadedContainer()
        var results: [EngineMeasurement] = []
        for length in promptLengths {
            let measurement: EngineMeasurement = try await container.perform { context in
                let tokens = context.tokenizer.encode(text: text, addSpecialTokens: false)
                guard tokens.count >= length else {
                    throw AgentError.invalidRequest("text has \(tokens.count) tokens, needs \(length)")
                }
                let input = LMInput(tokens: MLXArray(Array(tokens.prefix(length))))
                let parameters = GenerateParameters(maxTokens: decodeTokens, temperature: 0)
                var info: GenerateCompletionInfo?
                for await generation in try generate(input: input, parameters: parameters, context: context) {
                    if case .info(let completion) = generation { info = completion }
                }
                guard let info else { throw AgentError.invalidRequest("no completion info") }
                return EngineMeasurement(
                    promptTokens: info.promptTokenCount, promptSeconds: info.promptTime,
                    generatedTokens: info.generationTokenCount, generateSeconds: info.generateTime,
                    peakMemoryBytes: Memory.peakMemory)
            }
            results.append(measurement)
            Memory.clearCache()
        }
        return results
    }
}
