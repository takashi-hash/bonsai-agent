import Foundation
import ToolKit

/// Returns the id of the call it runs in and whether it sees the answer's record (ToolCallContext),
/// and leaves "call_id" in that record.
struct CallIDTool: AgentTool {
    let name = "call_id"
    let description = "呼び出しの識別子を返す"
    let parameters: [ToolParameter] = []

    func call(_ arguments: ToolArguments) async throws -> String {
        ToolCallContext.turn?.remember(name)
        return "\(ToolCallContext.callID?.uuidString ?? "なし") \(ToolCallContext.turn == nil ? "記録なし" : "記録あり")"
    }
}
