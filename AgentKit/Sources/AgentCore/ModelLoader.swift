import Foundation
import MLX
// No name from MLXLLM is used here, but it has to be linked: loadModelContainer finds its model
// factory at run time by class name (MLXLLM.TrampolineModelFactory).
import MLXLLM
import MLXLMCommon

/// Reads the MLX pack from disk and warms up the GPU kernels, so the first message is not the slow one.
enum ModelLoader {
    static func loadAndWarmUp(_ directory: URL) async throws -> ModelContainer {
        guard FileManager.default.fileExists(atPath: directory.appending(path: "config.json").path) else {
            throw AgentError.modelNotFound(directory.path)
        }
        let container = try await loadModelContainer(from: directory, using: LocalTokenizerLoader())
        try await container.perform { context in
            let tokens = context.tokenizer.encode(text: "こんにちは", addSpecialTokens: false)
            let input = LMInput(tokens: MLXArray(tokens))
            let parameters = GenerateParameters(maxTokens: 1, temperature: 0)
            for await _ in try generate(input: input, parameters: parameters, context: context) {}
        }
        return container
    }
}
