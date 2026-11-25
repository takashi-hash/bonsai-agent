import ToolKit

/// How a scripted Mac (ScriptedMac) answers a request: the other Mac's reply `text`, with `files`
/// that come back with it (saved where the app saves them, the main working folder's
/// `received/<short id>/`); or a `failure`, one of the reasons the other Mac sends (declined, busy,
/// timedOut, canceled, failed). `when` chooses the reply by a part of the task; without it the
/// reply fits any task.
public struct MacReply: Codable, Sendable, SchemaKeyed {
    public var when: String?
    public var text: String?
    public var files: [ReplyFile]?
    public var failure: MacAnswer.Failure?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case when, text, files, failure
    }

    static let nested: [CodingKeys: ScenarioSchema] = [.files: .array(ReplyFile.schema)]

    /// Why the reply says two things at once, or nothing, or nil: it is a text (with files) or a
    /// failure.
    var conflict: String? {
        switch (text, failure) {
        case (nil, nil): "返事に text も failure もありません"
        case (.some, .some): "返事に text と failure の両方があります"
        case (nil, .some) where files != nil: "失敗の返事にはファイルを付けられません"
        default: nil
        }
    }
}
