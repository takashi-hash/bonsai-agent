import WebKit

/// Hands WebKit's navigation decisions to the guard.
struct GuardedNavigation: WebPage.NavigationDeciding {
    let guardian: FormSubmissionGuard

    mutating func decidePolicy(
        for action: WebPage.NavigationAction, preferences: inout WebPage.NavigationPreferences
    ) async -> WKNavigationActionPolicy {
        await guardian.decide(action)
    }
}
