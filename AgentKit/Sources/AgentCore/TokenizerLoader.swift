import Foundation
import MLXLMCommon
import Tokenizers

/// Loads the tokenizer (and chat template) from the model folder with swift-transformers.
struct LocalTokenizerLoader: MLXLMCommon.TokenizerLoader {
    func load(from directory: URL) async throws -> any MLXLMCommon.Tokenizer {
        TokenizerBridge(try await AutoTokenizer.from(modelFolder: directory))
    }
}
