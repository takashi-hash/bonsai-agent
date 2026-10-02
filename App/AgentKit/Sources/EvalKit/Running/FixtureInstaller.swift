import DocumentFixtures
import Foundation

/// Writes a scenario's starting folders and files into a sandbox. "{definitions}" inside a file's
/// text becomes the sandbox's definitions folder, so a definition file can name a script there.
enum FixtureInstaller {
    static func install(_ fixture: Fixture, in sandbox: EvalSandbox) throws {
        for path in fixture.folders ?? [] {
            try FileManager.default.createDirectory(at: sandbox.url(path), withIntermediateDirectories: true)
        }
        for file in fixture.files ?? [] {
            let text = (file.text ?? "").replacingOccurrences(of: EvalSandbox.definitionsMarker, with: sandbox.definitions.path)
            try DocumentFixtures.write(text, as: file.format ?? .text, to: sandbox.url(file.path))
        }
    }
}
