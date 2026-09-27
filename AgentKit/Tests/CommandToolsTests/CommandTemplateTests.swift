import Testing

@testable import CommandTools

struct CommandTemplateTests {
    /// A placeholder is replaced wherever it stands in a word, as often as it appears; a value keeps
    /// its spaces; one without a value stays.
    @Test func fillsEveryPlaceholderInsideTheWords() {
        let command = ["/usr/bin/wc", "-l", "{path}", "--title={name}-{name}", "{other}"]

        #expect(
            CommandTemplate.fill(command, with: ["path": "a b.md", "name": "x"])
                == ["/usr/bin/wc", "-l", "a b.md", "--title=x-x", "{other}"])
    }
}
