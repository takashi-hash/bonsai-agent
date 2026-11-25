import Darwin

extension PeerLinkError {
    /// `cannotWrite` for `name`, with the system's reason (`code`: the errno of the call that failed).
    static func cannotWrite(_ name: String, errno code: Int32) -> PeerLinkError {
        .cannotWrite("\(name): \(String(cString: strerror(code)))")
    }
}
