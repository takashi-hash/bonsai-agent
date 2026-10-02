import AgentFiles

/// A procedure the person chose to run in the ライブラリ window, with the input values they gave,
/// for the chat to take (ChatRequests; ChatView watches it and starts the run).
struct ProcedureRequest: Equatable {
    let definition: ProcedureDefinition
    let inputs: [String: String]
}
