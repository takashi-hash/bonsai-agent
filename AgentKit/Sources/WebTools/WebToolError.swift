import ToolKit

/// Why a web tool refused or failed. The description goes back to the model, so it says what to do.
public enum WebToolError: Error, Equatable, CustomStringConvertible {
    case unsupportedAddress(String)
    case loadFailed(String, reason: String)
    case timedOut(String)
    case failedBefore(String)
    case noPage
    case elementNotFound(String)
    case notAField(String)
    case sensitiveField(String)
    case noSuchOption(String, option: String)
    case submissionRefused

    /// What to do after a page could not be opened (the same for every such failure).
    private static let tryAnother = "同じアドレスは使わず、search_web で別のページを探すか、開けなかったことをユーザーに伝えてください"

    public var description: String {
        switch self {
        case .unsupportedAddress(let address):
            "開けるのは http:// か https:// のページだけです: \(address)。手元のファイルはウェブのツールでは開けません"
        case .loadFailed(let address, let reason):
            "ページを開けませんでした: \(address)（\(reason)）。\(Self.tryAnother)"
        case .timedOut(let address):
            "ページが応答しませんでした: \(address)。\(Self.tryAnother)"
        case .failedBefore(let address):
            "\(address) はこの回答の中で一度開けませんでした。\(Self.tryAnother)"
        case .noPage:
            "開いているページがありません。先に open_page で開いてください"
        case .elementNotFound(let ref):
            "\(ref) が見つかりません。ページが変わった可能性があります。open_page で開き直して、新しい番号を確かめてください"
        case .notAField(let ref):
            "\(ref) は入力欄ではありません。押すときは text を付けずに呼んでください"
        case .sensitiveField(let ref):
            "\(ref) はパスワードやカード番号の欄なので入力しません。右のページでユーザーに入力してもらってください"
        case .noSuchOption(let ref, let option):
            "\(ref) に「\(option)」という選択肢がありません"
        case .submissionRefused:
            "ユーザーがフォームの送信を許可しなかったので、送信していません。\(RefusalAdvice.text)"
        }
    }
}
