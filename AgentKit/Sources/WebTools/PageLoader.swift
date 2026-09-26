import Foundation
import WebKit

/// Waits for pages the way a person does: gives up on a site that does not answer, and reads a page
/// as soon as its text is there instead of waiting for every image and ad. The page open before a
/// navigation is marked, so the new page is told apart from it.
@MainActor
final class PageLoader {
    let page: WebPage
    let timeouts: PageTimeouts

    init(page: WebPage, timeouts: PageTimeouts) {
        self.page = page
        self.timeouts = timeouts
    }

    /// Where a navigation is: still on the marked page, the new page loading, or readable.
    private enum State: String {
        case old
        case loading
        case ready
    }

    /// Marks the page that is open now; call it right before leaving it.
    func markCurrentPage() async {
        _ = try? await page.callJavaScript(PageScripts.mark, contentWorld: .defaultClient)
    }

    /// Loads `url` until it can be read. Throws `timedOut` when the site does not answer or the page
    /// does not become readable, `loadFailed` when loading fails.
    func load(_ url: URL, address: String) async throws {
        await markCurrentPage()
        let failure = FailureBox()
        let loading = Task {
            do {
                for try await _ in self.page.load(URLRequest(url: url)) {}
            } catch {
                failure.reason = "\(error)"
            }
        }
        defer { loading.cancel() }
        let started = ContinuousClock.now
        while true {
            if let reason = failure.reason { throw WebToolError.loadFailed(address, reason: reason) }
            try checkCancellation()
            let waited = ContinuousClock.now - started
            switch await state() {
            case .ready:
                return try await Task.sleep(for: timeouts.settle)
            case .old where waited > timeouts.connect, .loading where waited > timeouts.read:
                page.stopLoading()
                throw WebToolError.timedOut(address)
            case .old, .loading:
                try await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    /// After a click (the page must have been marked before it): waits while the person is asked
    /// about a form, then until the page the click led to is readable. A click that leads nowhere
    /// costs `navigationStart`; a page that stays half loaded is read as it is.
    func waitAfterClick(asking: () -> Bool) async throws {
        var started = ContinuousClock.now
        while true {
            try checkCancellation()
            if asking() {
                started = ContinuousClock.now
                try await Task.sleep(for: .milliseconds(100))
                continue
            }
            let waited = ContinuousClock.now - started
            switch await state() {
            case .ready:
                return try await Task.sleep(for: timeouts.settle)
            case .old where !page.isLoading && waited > timeouts.navigationStart:
                return
            case .old where waited > timeouts.connect:
                page.stopLoading()
                throw WebToolError.timedOut(page.url?.absoluteString ?? "")
            case .loading where waited > timeouts.read:
                page.stopLoading()
                return
            case .old, .loading:
                try await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    private func state() async -> State {
        guard let value = try? await page.callJavaScript(PageScripts.state, contentWorld: .defaultClient) as? String else {
            return .loading
        }
        return State(rawValue: value) ?? .loading
    }

    /// The stop button cancels the answer; the page stops loading with it.
    private func checkCancellation() throws {
        if Task.isCancelled {
            page.stopLoading()
            throw CancellationError()
        }
    }

    /// Where the loading task leaves its error for the waiting loop (both on the main actor).
    @MainActor
    private final class FailureBox {
        var reason: String?
    }
}
