/// How the stand-in person answers every card in a scenario (see Scenario.approval).
public enum ApprovalPolicy: String, Codable, Sendable {
    case approve
    case deny
}
