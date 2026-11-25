/// Why a request to another Mac did not go (MacAsking). The description goes back to the model.
public enum MacAskingError: Error, Equatable, CustomStringConvertible {
    /// The Mac with this handle cannot be asked now: unpaired since the conversation started, or
    /// 「ほかの Mac とつなぐ」 was turned off.
    case notAskable(String)
    /// The work does not run in a conversation of the person's own: one that answers another Mac's
    /// request (requests do not chain), or none.
    case notFromHere

    public var description: String {
        switch self {
        case .notAskable(let handle):
            "\(handle) には今は頼めません（ペアリングが外れたか、「ほかの Mac とつなぐ」がオフです）"
        case .notFromHere:
            "この会話からはほかの Mac に頼めません。自分のツールで行ってください"
        }
    }
}
