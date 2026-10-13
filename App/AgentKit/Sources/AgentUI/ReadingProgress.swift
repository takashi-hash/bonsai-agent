/// How far the model has read what it was given, shown next to the typing dots while a long read
/// runs (a 4,000-token document takes about 36 s before the first word). A short read reports
/// only once, when it is done, so it never shows.
struct ReadingProgress: Equatable {
    /// The part read, 0..<1.
    let fraction: Double

    /// What a `.reading` event leaves on screen: the progress of a read still running, or nil once
    /// it is done (the answer follows at once).
    static func after(done: Int, of total: Int) -> ReadingProgress? {
        done < total ? ReadingProgress(fraction: Double(done) / Double(total)) : nil
    }

    /// "読んでいます 37%"
    var label: String {
        "読んでいます \(Int(fraction * 100))%"
    }
}
