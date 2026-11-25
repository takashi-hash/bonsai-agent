import CryptoKit
import Darwin
import Foundation
import Testing

@testable import PeerLink

/// Where received files land and what is refused: limits, sizes, hashes, links, and what a saved
/// file may do.
struct ReceivedFileWriterTests {
    private let session = UUID(uuidString: "1A2B3C4D-0000-4000-8000-000000000000")!
    /// The session's folder: named by the first 8 hex digits of its id.
    private let sessionFolder = "received/1a2b3c4d"

    /// A saved file lands in the session's folder under a free name, cannot run, and is quarantined.
    /// A name as long as can be is shortened before the number, its extension too when that is
    /// longer than an extension is kept.
    @Test(arguments: [
        ("run.sh", "run 2.sh"),
        ("a." + String(repeating: "x", count: 253), "a." + String(repeating: "x", count: 251) + " 2"),
    ])
    func aFileLandsUnderAFreeNameAndCannotRun(_ name: String, _ freeName: String) async throws {
        let folder = try TemporaryFolder()
        let writer = ReceivedFileWriter(ReceivedFolder(in: folder.url), reserve: 0)
        _ = try folder.file("\(sessionFolder)/\(name)", Data("前からある".utf8))
        let script = Data("#!/bin/sh\necho hi\n".utf8)

        let saved = try await writer.receive([info(name, script)], session: session, next: serving([script]))

        #expect(folder.names(sessionFolder) == [freeName, name].sorted())
        #expect(saved.map(\.lastPathComponent) == [freeName])
        #expect(try Data(contentsOf: saved[0]) == script)
        let mode = try #require(try FileManager.default.attributesOfItem(atPath: saved[0].path)[.posixPermissions] as? Int)
        #expect(mode & 0o111 == 0)
        #expect(getxattr(saved[0].path, "com.apple.quarantine", nil, 0, 0, 0) > 0)
    }

    /// A file that sends more than it declared, or less, or other bytes, is removed, and so are the
    /// files of the same message saved before it. No temporary file stays behind.
    @Test(arguments: [
        (Data("abcdef".utf8), PeerLinkError.sizeMismatch("b.txt")),
        (Data("ab".utf8), PeerLinkError.closed),
        (Data("abX".utf8), PeerLinkError.hashMismatch("b.txt")),
    ])
    func aFileThatIsNotWhatWasDeclaredLeavesNothing(_ sent: Data, _ error: PeerLinkError) async throws {
        let folder = try TemporaryFolder()
        let writer = ReceivedFileWriter(ReceivedFolder(in: folder.url), reserve: 0)
        let first = Data("first".utf8)
        let declared = [info("a.txt", first), info("b.txt", Data("abc".utf8))]

        await #expect(throws: error) {
            try await writer.receive(declared, session: session, next: serving([first, sent]))
        }
        #expect(folder.names(sessionFolder).isEmpty)
    }

    /// Files that would pass the session's quota, or leave too little free space, are refused before
    /// anything is written.
    @Test func filesOverTheQuotaOrTheFreeSpaceAreRefusedUpFront() async throws {
        let folder = try TemporaryFolder()
        _ = try folder.file("\(sessionFolder)/earlier.bin", Data(count: 60))
        let forty = Data(count: 40)
        let full = ReceivedFileWriter(ReceivedFolder(in: folder.url), quota: 99, reserve: 0)
        await #expect(throws: PeerLinkError.quotaExceeded) {
            try await full.receive([info("more.bin", forty)], session: session, next: serving([forty]))
        }

        let crowded = ReceivedFileWriter(ReceivedFolder(in: folder.url), reserve: .max)
        await #expect(throws: PeerLinkError.notEnoughSpace) {
            try await crowded.receive([info("more.bin", forty)], session: session, next: serving([forty]))
        }
        #expect(folder.names(sessionFolder) == ["earlier.bin"])
    }

    /// A `received` that is a symbolic link (to somewhere the files must not go) is refused.
    @Test func aLinkInPlaceOfTheFolderIsRefused() async throws {
        let folder = try TemporaryFolder()
        let elsewhere = try TemporaryFolder()
        try FileManager.default.createSymbolicLink(at: folder.url.appending(path: "received"), withDestinationURL: elsewhere.url)
        let writer = ReceivedFileWriter(ReceivedFolder(in: folder.url), reserve: 0)
        let bytes = Data("x".utf8)

        await #expect(throws: PeerLinkError.unsafeFolder(folder.url.appending(path: "received").path)) {
            try await writer.receive([info("x.txt", bytes)], session: session, next: serving([bytes]))
        }
        #expect(elsewhere.names("").isEmpty)
    }

    private func info(_ name: String, _ contents: Data) -> FileInfo {
        FileInfo(name: name, size: Int64(contents.count), sha256: FileInfo.hex(SHA256.hash(data: contents)))
    }

    /// Hands out each file's bytes (by index) from the requested offset, in chunks of at most 4
    /// bytes; past the end of what a file has, the sender is gone.
    private func serving(_ files: [Data]) -> (Int, Int64) async throws -> Data {
        { index, offset in
            let bytes = files[index].dropFirst(Int(offset)).prefix(4)
            guard !bytes.isEmpty else { throw PeerLinkError.closed }
            return Data(bytes)
        }
    }
}
