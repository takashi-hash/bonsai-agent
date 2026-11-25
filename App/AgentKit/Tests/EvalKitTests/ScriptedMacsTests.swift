import AgentCore
import Foundation
import Testing
import ToolKit

@testable import EvalKit

/// The scripted Macs a scenario declares answer ask_agent as the paired Macs would: by the first
/// reply that fits the text the Mac received, with the reply's files where the app saves them, or
/// after the wait, and every request kept for the trace.
struct ScriptedMacsTests {
    static let studio = ScriptedMac(
        name: "Mac Studio",
        replies: [
            MacReply(when: "売上", text: "合計は 1,350,000円です", files: [ReplyFile(name: "売上.txt", text: "合計 1,350,000円")]),
            MacReply(when: "予定", failure: .declined),
            MacReply(text: "分かりませんでした"),
        ])

    /// The reply comes from the first one whose `when` the text the Mac received contains (case and
    /// spaces ignored), or that has none: a word only in a path the agent wrote, which reached the
    /// Mac as the file's name, does not count. With no reply that fits, the request fails as one
    /// that failed there.
    @Test func eachRequestGetsTheFirstReplyThatFits() async throws {
        let main = FileManager.default.temporaryDirectory.appending(path: "scripted-macs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: main) }
        let air = ScriptedMac(name: "Air", replies: [MacReply(when: "天気", text: "晴れ")])
        let macs = ScriptedMacs([Self.studio, air], folders: InMemoryWorkingFolders([main]))
        #expect(macs.macs().map(\.handle) == ["mac:Mac-Studio", "mac:Air"])

        let cases: [(mac: Int, task: String, text: String, answer: MacAnswer, replied: Bool)] = [
            (0, "4月の 売上 を教えて", "4月の 売上 を教えて", .result("合計は 1,350,000円です", files: []), true),
            (0, "来週の予定は？", "来週の予定は？", .failure(.declined), false),
            (0, "予定/メモ.txt を見て", "メモ.txt を見て", .result("分かりませんでした", files: []), true),
            (1, "売上を教えて", "売上を教えて", .failure(.failed), false),
        ]
        for (index, item) in cases.enumerated() {
            let id = try macs.send(item.task, as: item.text, files: [], to: macs.macs()[item.mac], in: UUID())
            var answer = await macs.answer(to: id)
            if case .result(let text, let files) = answer {
                // Where the files landed is checked below.
                #expect(files.count == (item.text.contains("売上") ? 1 : 0))
                answer = .result(text, files: [])
            }
            #expect(answer == item.answer, "\(item.task)")
            #expect(macs.requests[index].replied == item.replied)
        }
    }

    /// A reply with `stillRunning` ends the wait without its answer; the answer comes after the
    /// turn, as the note the app tells for a request the agent sent (by the Mac's handle, without
    /// the note that it was sent), with its files where a reply's land, and only once.
    @Test func aReplyAfterTheWaitComesAsALateNote() async throws {
        let main = FileManager.default.temporaryDirectory.appending(path: "scripted-macs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: main) }
        let late = ScriptedMac(
            name: "Studio",
            replies: [
                MacReply(when: "数えて", text: "48 個です", files: [ReplyFile(name: "数.txt", text: "48")], stillRunning: true),
                MacReply(failure: .busy, stillRunning: true),
            ])
        let macs = ScriptedMacs([late], folders: InMemoryWorkingFolders([main]))

        let counted = try macs.send("箱を数えて", as: "箱を数えて", files: [], to: macs.macs()[0], in: UUID())
        let busy = try macs.send("ほかのこと", as: "ほかのこと", files: [], to: macs.macs()[0], in: UUID())
        #expect(await macs.answer(to: counted) == .stillRunning)
        #expect(await macs.answer(to: busy) == .stillRunning)
        #expect(macs.requests.map(\.replied) == [false, false])

        let notes = await macs.lateNotes { $0.lastPathComponent }

        #expect(notes == [
            AskingNote.result(from: "mac:Studio", reply: "48 個です", files: ["数.txt"]),
            AskingNote.failure(of: "mac:Studio", reason: .busy),
        ])
        let landed = main.appending(path: "received/\(counted.uuidString.prefix(8).lowercased())/数.txt")
        #expect(try String(contentsOf: landed, encoding: .utf8) == "48")
        #expect(macs.requests.map(\.replied) == [true, false])
        #expect(await macs.lateNotes { $0.lastPathComponent }.isEmpty)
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
