/// What "アプリのデータを消す" did: how much it freed, and the person's own files it left in the
/// app's folder.
public struct ErasureResult: Sendable, Equatable {
    public let freedBytes: Int64
    /// Names of files and folders in the app's folder that the app did not make.
    public let keptFiles: [String]

    public init(freedBytes: Int64, keptFiles: [String]) {
        self.freedBytes = freedBytes
        self.keptFiles = keptFiles
    }
}
