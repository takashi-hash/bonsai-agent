import Foundation
import Vision

/// Reads the text in an image with Vision (Japanese and English).
/// The first recognition after installing a new build takes about 30 s (Vision prepares its model
/// once per executable); after that it takes about 0.2 s.
enum ImageTextRecognizer {
    static func text(in url: URL) async throws -> String {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = [Locale.Language(identifier: "ja-JP"), Locale.Language(identifier: "en-US")]
        request.usesLanguageCorrection = true
        let observations = try await request.perform(on: url)
        return observations.map(\.transcript).joined(separator: "\n")
    }
}
