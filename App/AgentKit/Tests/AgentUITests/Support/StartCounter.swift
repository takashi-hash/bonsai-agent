/// Counts how many times a conversation was started.
actor StartCounter {
    private(set) var count = 0

    func next() {
        count += 1
    }
}
