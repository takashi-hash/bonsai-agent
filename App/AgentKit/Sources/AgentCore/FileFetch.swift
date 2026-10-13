import Foundation

/// Downloads one file, continuing from what is already in it (HTTP Range), so a download that was
/// stopped or failed picks up where it ended. Writes as the bytes arrive: the model's 8.6 GB never
/// sit in memory.
final class FileFetch: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    // Touched only on the session's serial delegate queue.
    private let file: URL
    private let progress: @Sendable (Int64) -> Void
    private var handle: FileHandle?
    private var written: Int64
    private var continuation: CheckedContinuation<Void, Error>?
    private var failure: (any Error)?

    private init(file: URL, written: Int64, progress: @escaping @Sendable (Int64) -> Void) {
        self.file = file
        self.written = written
        self.progress = progress
    }

    /// Fetches `source` into `file` until it holds `size` bytes, reporting the bytes it holds as they
    /// grow. A file already bigger than `size` is started again.
    static func fetch(
        _ source: URL, to file: URL, size: Int64, progress: @escaping @Sendable (Int64) -> Void
    ) async throws {
        var have = Int64((try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        if have == size, FileManager.default.fileExists(atPath: file.path) {
            progress(size)
            return
        }
        if have > size {
            try FileManager.default.removeItem(at: file)
            have = 0
        }
        if !FileManager.default.fileExists(atPath: file.path) {
            FileManager.default.createFile(atPath: file.path, contents: nil)
        }
        var request = URLRequest(url: source)
        if have > 0 { request.setValue("bytes=\(have)-", forHTTPHeaderField: "Range") }

        let fetch = FileFetch(file: file, written: have, progress: progress)
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        let session = URLSession(configuration: .ephemeral, delegate: fetch, delegateQueue: queue)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: request)
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                queue.addOperation {
                    fetch.continuation = continuation
                    task.resume()
                }
            }
        } onCancel: {
            task.cancel()
        }
    }

    func urlSession(
        _ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        do {
            let handle = try FileHandle(forWritingTo: file)
            switch status {
            case 206:
                try handle.seekToEnd()
            case 200:
                // The server sent the whole file instead of the rest.
                try handle.truncate(atOffset: 0)
                written = 0
            default:
                throw ModelDownloadError.server(status)
            }
            self.handle = handle
            completionHandler(.allow)
        } catch {
            failure = error
            completionHandler(.cancel)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        do {
            try handle?.write(contentsOf: data)
            written += Int64(data.count)
            progress(written)
        } catch {
            failure = error
            dataTask.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        try? handle?.close()
        handle = nil
        if let failure {
            continuation?.resume(throwing: failure)
        } else if let error {
            let cancelled = (error as? URLError)?.code == .cancelled
            continuation?.resume(throwing: cancelled ? CancellationError() : error)
        } else {
            continuation?.resume()
        }
        continuation = nil
    }
}
