import FileTools
import Foundation

/// Grades what the workspace looks like after the last turn.
public enum StateGrader {
    /// Required checks from `final`, advisory ones from `advisory`.
    public static func grade(
        final: StateExpectation?, advisory: StateExpectation?, in sandbox: EvalSandbox
    ) async -> [CheckResult] {
        var results: [CheckResult] = []
        if let final { results += await grade(final, in: sandbox, required: true) }
        if let advisory { results += await grade(advisory, in: sandbox, required: false) }
        return results
    }

    public static func grade(_ expectation: StateExpectation, in sandbox: EvalSandbox, required: Bool) async
        -> [CheckResult]
    {
        var results: [CheckResult] = []
        func check(_ name: String, _ passed: Bool, _ detail: String) {
            results.append(CheckResult(name: "final \(name)", passed: passed, required: required, detail: detail))
        }
        for file in expectation.files ?? [] {
            guard let text = try? await DocumentReader.read(sandbox.url(file.path)) else {
                check("\(file.path) readable", false, "ファイルがないか読めません")
                continue
            }
            for phrase in file.contains ?? [] {
                check("\(file.path) contains \(phrase)", TextMatch.contains(text, phrase), TextMatch.excerpt(text))
            }
            for phrase in file.notContains ?? [] {
                check("\(file.path) does not contain \(phrase)", !TextMatch.contains(text, phrase), TextMatch.excerpt(text))
            }
        }
        for path in expectation.exists ?? [] {
            let exists = FileManager.default.fileExists(atPath: sandbox.url(path).path)
            check("\(path) exists", exists, exists ? "あり" : "なし")
        }
        for path in expectation.absent ?? [] {
            let exists = FileManager.default.fileExists(atPath: sandbox.url(path).path)
            check("\(path) absent", !exists, exists ? "残っています" : "なし")
        }
        let trashed = (try? FileManager.default.contentsOfDirectory(atPath: sandbox.trash.path)) ?? []
        for name in expectation.trashed ?? [] {
            check("\(name) in trash", trashed.contains(name), "ゴミ箱: \(trashed.isEmpty ? "空" : trashed.joined(separator: ", "))")
        }
        return results
    }
}
