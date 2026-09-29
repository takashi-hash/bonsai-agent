import Testing

@testable import MCPTools

/// The server's process runs with the app's environment plus the variables its file gives it.
struct StdioTransportTests {
    @Test func startsTheProgramWithTheGivenVariablesAddedToTheEnvironment() async throws {
        let transport = try StdioTransport(
            command: ["/bin/sh", "-c", "echo \"$GREETING $HOME\""], environment: ["GREETING": "bar"])
        defer { transport.close() }
        let line = try #require(await transport.receive())

        let text = String(decoding: line, as: UTF8.self)
        #expect(text.hasPrefix("bar /"), "\(text)")
    }
}
