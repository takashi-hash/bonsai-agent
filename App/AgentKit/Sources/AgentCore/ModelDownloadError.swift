import Foundation

/// Why a model download stopped. The files fetched so far stay, so the next try continues.
public enum ModelDownloadError: Error, Equatable, CustomStringConvertible {
    /// The disk is short of this many bytes for the rest of the download.
    case notEnoughSpace(needed: Int64)
    /// The server answered with this HTTP status instead of the file.
    case server(Int)
    /// The file arrived but its contents are not the published ones; it was removed.
    case corrupt(String)

    public var description: String {
        switch self {
        case .notEnoughSpace(let needed):
            "ディスクの空きが足りません（あと \(needed.formatted(.byteCount(style: .file))) 必要です）"
        case .server(let status):
            "ダウンロード元が応えませんでした（HTTP \(status)）。少し待ってからもう一度試してください"
        case .corrupt(let name):
            "\(name) の中身が正しくありませんでした。もう一度ダウンロードしてください"
        }
    }
}
