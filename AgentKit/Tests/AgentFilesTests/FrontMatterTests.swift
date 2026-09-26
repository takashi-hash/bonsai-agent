import Testing

@testable import AgentFiles

/// How the fields at the top of a definition file are read.
struct FrontMatterTests {
    @Test func readsFieldsListsAndTheText() throws {
        let matter = try FrontMatter(
            """
            ---
            name: web
            description: "ウェブで調べる: 何ページも"
            # 書きかけのメモは # で始める
            tools: search_web,  open_page
            ---

            本文です。
            """)
        #expect(matter.fields["name"] == "web")
        #expect(matter.fields["description"] == "ウェブで調べる: 何ページも")
        #expect(matter.list("tools") == ["search_web", "open_page"])
        #expect(matter.list("skills") == [])
        #expect(matter.body == "本文です。")
    }

    @Test func saysWhichLineIsWrong() {
        let error = #expect(throws: DefinitionError.self) {
            try FrontMatter("---\nname: web\n- search_web\n---\n本文")
        }
        #expect(error?.message.contains("3 行目") == true)
    }
}
