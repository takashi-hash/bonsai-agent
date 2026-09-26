import Foundation
import ToolKit

/// Returns the current date and time in a given time zone.
struct CurrentTimeTool: AgentTool {
    let name = "get_current_time"
    let description = "指定したタイムゾーンの現在の日付と時刻を返す"
    let parameters: [ToolParameter] = [
        .required("timezone", .string, "IANAタイムゾーン名。例: Asia/Tokyo, America/New_York")
    ]

    func call(_ arguments: ToolArguments) async throws -> String {
        let identifier = try arguments.string("timezone")
        guard let zone = TimeZone(identifier: identifier) else {
            return "不明なタイムゾーンです: \(identifier)"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.timeZone = zone
        formatter.dateFormat = "yyyy年M月d日 H時m分 (zzz)"
        return formatter.string(from: Date())
    }
}
