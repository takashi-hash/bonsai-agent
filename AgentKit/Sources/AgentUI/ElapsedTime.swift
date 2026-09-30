import Foundation

/// How a time the person waited is written on screen: "1.2 秒".
enum ElapsedTime {
    static func text(_ seconds: Double) -> String {
        String(format: "%.1f 秒", seconds)
    }
}
