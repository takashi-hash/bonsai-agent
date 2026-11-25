import Darwin
import Foundation

/// A folder held open by its descriptor, so that files made in it land in it even if a path on the
/// way changes, and so that its subfolders are entered without following symbolic links.
final class FolderHandle {
    let url: URL
    let descriptor: Int32

    /// The folder at `url`. Symbolic links on the way to it are followed: it is the app's own choice.
    init(_ url: URL) throws {
        let descriptor = open(url.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard descriptor >= 0 else { throw PeerLinkError.cannotWrite("\(url.path): \(String(cString: strerror(errno)))") }
        self.url = url
        self.descriptor = descriptor
    }

    private init(url: URL, descriptor: Int32) {
        self.url = url
        self.descriptor = descriptor
    }

    deinit {
        close(descriptor)
    }

    /// The subfolder `name`, made when missing. A symbolic link or a file in its place is refused.
    func subfolder(_ name: String) throws -> FolderHandle {
        if mkdirat(descriptor, name, 0o755) != 0, errno != EEXIST {
            throw PeerLinkError.cannotWrite("\(name): \(String(cString: strerror(errno)))")
        }
        let child = openat(descriptor, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard child >= 0 else { throw PeerLinkError.unsafeFolder(url.appending(path: name).path) }
        return FolderHandle(url: url.appending(path: name, directoryHint: .isDirectory), descriptor: child)
    }

    /// Removes the file `name` in this folder (nothing happens when it is not there).
    func remove(_ name: String) {
        unlinkat(descriptor, name, 0)
    }
}
