import Foundation
import Testing

@testable import ToolKit

/// How a program named in a definition file is found.
struct ProgramPathTests {
    @Test func findsAFullPathABareNameAndAHomePath() {
        #expect(ProgramPath.locate("/bin/ls")?.path == "/bin/ls")
        #expect(ProgramPath.locate("ls")?.path == "/bin/ls")
        #expect(ProgramPath.locate("no-such-program-here") == nil)
        #expect(ProgramPath.locate("/no/such/file") == nil)
        let home = URL(fileURLWithPath: "/private")
        #expect(ProgramPath.expandingHome("~/mcp/a.py", home: home) == "/private/mcp/a.py")
        #expect(ProgramPath.expandingHome("~x", home: home) == "~x")
    }
}
