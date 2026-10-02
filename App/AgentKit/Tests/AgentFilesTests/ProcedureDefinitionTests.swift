import Foundation
import Testing

@testable import AgentFiles

/// How a procedure file's inputs and steps are read, and what a broken one is told.
struct ProcedureDefinitionTests {
    let file = URL(fileURLWithPath: "/definitions/Procedures/monthly-report.md")

    func procedure(inputs: String = "", steps: String) -> String {
        "---\nname: monthly-report\ndescription: 例\n\(inputs)---\n\(steps)\n"
    }

    @Test func readsInputsInOrderAndEveryKindOfStep() throws {
        let definition = try ProcedureDefinition(
            reading: """
                ---
                name: monthly-report
                description: reports の各ファイルを要約して報告書を作る
                inputs:
                  folder: reports
                  output: 月次報告-{年月}.docx
                ---
                1. 集める: {folder}/*.md
                2. 各ファイルに頼む: 売上・費用・課題を 3 行で
                3. まとめる: 月次報告の形に。数字はそのまま
                4. 子に頼む: @web 数字に関わる制度の変更があれば調べて足す
                5. 書き出す: {output}
                6. 検査する: 見出し「売上」「課題」がある
                7. 確かめる: 売上と費用の数字が入力の文書と同じ
                """, file: file)

        #expect(
            definition
                == ProcedureDefinition(
                    name: "monthly-report", description: "reports の各ファイルを要約して報告書を作る",
                    inputs: [
                        ProcedureInput(key: "folder", defaultValue: "reports"),
                        ProcedureInput(key: "output", defaultValue: "月次報告-{年月}.docx"),
                    ],
                    steps: [
                        .collect(pattern: "{folder}/*.md"),
                        .askEachFile(request: "売上・費用・課題を 3 行で"),
                        .combine(request: "月次報告の形に。数字はそのまま"),
                        .askAgent(name: "web", request: "数字に関わる制度の変更があれば調べて足す"),
                        .write(path: "{output}"),
                        .check(contains: ["売上", "課題"]),
                        .verify(requirement: "売上と費用の数字が入力の文書と同じ"),
                    ],
                    file: file))
    }

    /// The numbers are for the person; inputs are needed only when a step names one.
    @Test func stepsNeedNoNumbersAndInputsMayBeAbsent() throws {
        let definition = try ProcedureDefinition(
            reading: procedure(steps: "集める: notes/*.md\nまとめる: 一覧に\n書き出す: 一覧-{日付}.txt"), file: file)

        #expect(definition.inputs.isEmpty)
        #expect(definition.steps == [.collect(pattern: "notes/*.md"), .combine(request: "一覧に"), .write(path: "一覧-{日付}.txt")])
    }

    /// Also the order of the steps: each kind needs the step it works on before it, and a default
    /// value may not name another input.
    @Test(arguments: [
        ("", "1. 読む: notes/*.md", "知らない段の種類「読む」（使えるのは 集める・各ファイルに頼む・まとめる・子に頼む・書き出す・検査する・確かめる）"),
        ("", "1. 子に頼む: 最新の情報を調べる", "子に頼む: 「@名前 頼む文」の形にしてください"),
        ("", "1. 子に頼む: @web", "子に頼む: 「@名前 頼む文」の形にしてください"),
        ("", "1. 子に頼む: @Web 調べる", "name「Web」は英小文字・数字・- で"),
        ("", "1. 確かめる:", "「確かめる:」の後に内容がありません"),
        ("", "1. 集める: notes/*.md\n2. 確かめる: 数字が同じ", "「確かめる」の前に「各ファイルに頼む」か「まとめる」か「子に頼む」を置いてください"),
        ("", "1. 集める: {folder}/*.md", "「{folder}」という入力はありません"),
        ("inputs:\n  folder: reports\n  output: 報告-{folder}.md\n", "1. 集める: {folder}/*.md\n2. まとめる: 一覧に\n3. 書き出す: {output}",
         "入力の既定値に使えるのは {年月} と {日付} だけです"),
        ("", "", "段がありません"),
        ("", "1. 集める notes/*.md", "「種類: 内容」の形"),
        ("", "1. まとめる:", "「まとめる:」の後に内容がありません"),
        ("", "1. 検査する: 見出しがある", "「」で囲んだ文字がありません"),
        ("", "1. 各ファイルに頼む: 要点を 3 行で", "「各ファイルに頼む」の前に「集める」を置いてください"),
        ("", "1. まとめる: 一覧に", "「まとめる」の前に「集める」か「子に頼む」を置いてください"),
        ("", "1. 集める: notes/*.md\n2. 書き出す: 結果.txt", "「書き出す」の前に「各ファイルに頼む」か「まとめる」か「子に頼む」を置いてください"),
        ("", "1. 集める: notes/*.md\n2. まとめる: 一覧に\n3. 検査する: 「要点」がある", "「検査する」の前に「書き出す」を置いてください"),
    ])
    func saysWhatToFixInAnInputOrAStep(inputs: String, steps: String, reason: String) {
        let error = #expect(throws: DefinitionError.self) {
            try ProcedureDefinition(reading: procedure(inputs: inputs, steps: steps), file: file)
        }
        #expect(error?.message.contains(reason) == true, "\(error?.message ?? "no error")")
    }
}
