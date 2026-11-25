import Foundation

/// Where the files another Mac sends land: `received/<short id>/` in the main working folder, one
/// folder per session. The app, the evaluation's scripted Macs and the writer (ReceivedFileWriter)
/// all place and name received files through it.
public struct ReceivedFolder: Sendable {
    /// The main working folder.
    let main: URL

    public init(in main: URL) {
        self.main = main
    }

    /// Where a session's files go.
    public func folder(for session: UUID) -> URL {
        main.appending(path: "\(Self.name)/\(Self.shortID(session))", directoryHint: .isDirectory)
    }

    /// A session's folder name: the first 8 hex digits of its id, short enough to read in a path
    /// the person and the model see. Two sessions that share them share a folder; the files still
    /// never replace each other (IncomingFile).
    public static func shortID(_ session: UUID) -> String {
        String(session.uuidString.prefix(8)).lowercased()
    }

    /// A saved file's path from the main working folder (`received/<short id>/<name>`), as the
    /// model reads it.
    public static func path(of file: URL, session: UUID) -> String {
        "\(name)/\(shortID(session))/\(file.lastPathComponent)"
    }

    /// A session's folder, made when missing and held open: `received` and the session folder are
    /// entered without following symbolic links.
    func open(for session: UUID) throws -> FolderHandle {
        try FolderHandle(main).subfolder(Self.name).subfolder(Self.shortID(session))
    }

    private static let name = "received"
}
