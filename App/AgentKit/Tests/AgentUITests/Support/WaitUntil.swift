import Foundation

/// Waits until `condition` holds (work on other tasks makes it so), giving up after `seconds`; the
/// test checks the condition itself afterwards.
@MainActor
func waitUntil(_ seconds: Double = 5, _ condition: () -> Bool) async {
    let deadline = ContinuousClock.now + .seconds(seconds)
    while !condition(), ContinuousClock.now < deadline {
        try? await Task.sleep(for: .milliseconds(5))
    }
}
