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

    /// The indented lines belong to the key above them, not to the file's fields.
    @Test func readsIndentedLinesUnderAKeyWithAnEmptyValueAsItsMap() throws {
        let matter = try FrontMatter(
            """
            ---
            name: monthly-report
            inputs:
              output: "月次報告.docx"
              folder: reports
            ---
            本文
            """)
        #expect(matter.map("inputs").map(\.key) == ["output", "folder"])
        #expect(matter.map("inputs").map(\.value) == ["月次報告.docx", "reports"])
        #expect(matter.fields.keys.sorted() == ["inputs", "name"])
        #expect(matter.map("name").isEmpty)
    }

    /// The lines the parser refuses, and the maps the file kind refuses: here only `inputs` takes one.
    @Test(arguments: [
        ("name: web\n", "1 行目"),
        ("---\nname: web\n- search_web\n---\n本文", "3 行目"),
        ("---\nname: web\n  folder: reports\n---\n本文", "3 行目: 字下げ"),
        ("---\nname: web\ntools:\n  search_web: yes\n---\n本文", "tools の下の字下げした行は使えません"),
        ("---\nname: web\ninputs: folder\n---\n本文", "inputs は値を書かず、下に字下げして「項目: 値」を並べます"),
    ])
    func saysWhichLineOrKeyIsWrong(text: String, reason: String) {
        let error = #expect(throws: DefinitionError.self) {
            try FrontMatter(text).checkKeys(allowed: ["name", "tools", "inputs"], maps: ["inputs"])
        }
        #expect(error?.message.contains(reason) == true, "\(error?.message ?? "no error")")
    }

    /// Every kind of definition takes its name and its one line through here.
    @Test func theNameAndTheDescriptionKeepToTheirLimits() throws {
        func matter(name: String, description: String) throws -> FrontMatter {
            try FrontMatter("---\nname: \(name)\ndescription: \(description)\n---\n本文")
        }
        let tooLong = String(repeating: "長", count: DefinitionLimits.descriptionCharacters + 1)

        #expect(try matter(name: "web-2", description: "例").name() == "web-2")
        #expect(throws: DefinitionError.self) { try matter(name: "Web", description: "例").name() }
        #expect(throws: DefinitionError.self) { try matter(name: "web", description: tooLong).description() }
        #expect(throws: DefinitionError.self) { try matter(name: "web", description: "").description() }
    }
}
