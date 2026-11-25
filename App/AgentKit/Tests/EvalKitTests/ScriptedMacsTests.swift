import Foundation
import Testing
import ToolKit

@testable import EvalKit

/// The scripted Macs a scenario declares answer ask_agent as the paired Macs would: by the first
/// reply that fits the task, with the reply's files where the app saves them, and every request
/// kept for the trace.
struct ScriptedMacsTests {
    static let studio = ScriptedMac(
        name: "Mac Studio",
        replies: [
            MacReply(when: "売上", text: "合計は 1,350,000円です", files: [ReplyFile(name: "売上.txt", text: "合計 1,350,000円")]),
            MacReply(when: "予定", failure: .declined),
            MacReply(text: "分かりませんでした"),
        ])

    /// The reply comes from the first one whose `when` the task contains (case and spaces ignored),
    /// or that has none; with no reply that fits, the request fails as one that failed there.
    @Test func eachRequestGetsTheFirstReplyThatFits() async throws {
        let main = FileManager.default.temporaryDirectory.appending(path: "scripted-macs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: main) }
        let air = ScriptedMac(name: "Air", replies: [MacReply(when: "天気", text: "晴れ")])
        let macs = ScriptedMacs([Self.studio, air], folders: InMemoryWorkingFolders([main]))
        #expect(macs.macs().map(\.handle) == ["mac:Mac-Studio", "mac:Air"])

        let cases: [(mac: Int, task: String, answer: MacAnswer, replied: Bool)] = [
            (0, "4月の 売上 を教えて", .result("合計は 1,350,000円です", files: []), true),
            (0, "来週の予定は？", .failure(.declined), false),
            (0, "こんにちは", .result("分かりませんでした", files: []), true),
            (1, "売上を教えて", .failure(.failed), false),
        ]
        for (index, item) in cases.enumerated() {
            let id = try macs.send(item.task, as: item.task, files: [], to: macs.macs()[item.mac], in: UUID())
            var answer = await macs.answer(to: id)
            if case .result(let text, let files) = answer {
                // Where the files landed is checked below.
                #expect(files.count == (item.task.contains("売上") ? 1 : 0))
                answer = .result(text, files: [])
            }
            #expect(answer == item.answer, "\(item.task)")
            #expect(macs.requests[index].replied == item.replied)
        }
    }

    /// A reply's files land in the main working folder's received/<short id>/, as the app saves what
    /// comes back; the trace keeps the Mac, the text it got and the names of the files that went.
    @Test func aReplysFilesLandWhereTheAppSavesThem() async throws {
        let main = FileManager.default.temporaryDirectory.appending(path: "scripted-macs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: main) }
        let macs = ScriptedMacs([Self.studio], folders: InMemoryWorkingFolders([main]))
        let sent = main.appending(path: "見積.txt")

        let id = try macs.send("見積.txt と売上を見て", as: "見積.txt と売上を見て", files: [sent], to: macs.macs()[0], in: UUID())
        let answer = await macs.answer(to: id)

        let landed = main.appending(path: "received/\(id.uuidString.prefix(8).lowercased())/売上.txt")
        #expect(answer == .result("合計は 1,350,000円です", files: [landed]))
        #expect(try String(contentsOf: landed, encoding: .utf8) == "合計 1,350,000円")
        #expect(macs.requests == [TurnTrace.MacRequest(mac: "Mac Studio", text: "見積.txt と売上を見て", files: ["見積.txt"], replied: true)])
    }
}
