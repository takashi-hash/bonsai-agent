import DocumentFixtures
import Foundation

/// Writes a scenario's starting folders and files into a sandbox.
enum FixtureInstaller {
    static func install(_ fixture: Fixture, in sandbox: EvalSandbox) throws {
        for path in fixture.folders ?? [] {
            try FileManager.default.createDirectory(at: sandbox.url(path), withIntermediateDirectories: true)
        }
        for file in fixture.files ?? [] {
            try DocumentFixtures.write(file.text, as: file.format ?? .text, to: sandbox.url(file.path))
        }
    }
}
