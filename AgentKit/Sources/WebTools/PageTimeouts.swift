/// How long the browser waits for pages before giving up.
public struct PageTimeouts: Sendable {
    /// The site has not answered by then: give up.
    public var connect: Duration
    /// The page is not readable by then: give up.
    public var read: Duration
    /// Pages often keep drawing for a moment after they become readable.
    public var settle: Duration
    /// How long a click has to start loading a new page before it counts as staying on the page.
    public var navigationStart: Duration

    public init(
        connect: Duration = .seconds(8), read: Duration = .seconds(15), settle: Duration = .milliseconds(300),
        navigationStart: Duration = .seconds(1)
    ) {
        self.connect = connect
        self.read = read
        self.settle = settle
        self.navigationStart = navigationStart
    }
}
