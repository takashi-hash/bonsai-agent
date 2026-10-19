/// The lengths the settings window offers for 会話を整理する長さ (Compaction.limit, in tokens). From
/// the measurements in docs/conversations.md: writing slows from 20 tokens/s to 17 at 16k and 11 at 32k.
enum CompactionLength: Int, CaseIterable, Identifiable {
    case short = 10_000
    case standard = 20_000
    case long = 30_000

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .short: "短め"
        case .standard: "標準"
        case .long: "長め"
        }
    }

    var detail: String {
        switch self {
        case .short: "前の話を早めにまとめます。答えが速いまま続きます。"
        case .standard: "おすすめ。"
        case .long: "前の話を長く覚えています。長くなるほど答えが遅くなります（3 万トークンで約半分の速さ）。"
        }
    }
}
