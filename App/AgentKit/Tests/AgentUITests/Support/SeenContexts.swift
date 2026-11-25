import Foundation
import ToolKit

/// What a scripted conversation saw of the work around it when it was sent a message: the
/// conversation its cards belong to (with its rules) and the call its changes are recorded under.
actor SeenContexts {
    private(set) var scopes: [ConversationScope?] = []
    private(set) var callIDs: [UUID?] = []

    func add(_ scope: ConversationScope?, callID: UUID?) {
        scopes.append(scope)
        callIDs.append(callID)
    }
}
