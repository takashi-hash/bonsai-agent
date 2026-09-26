/// The messages a scripted conversation was sent.
actor SentMessages {
    private(set) var all: [String] = []

    func add(_ text: String) {
        all.append(text)
    }
}
