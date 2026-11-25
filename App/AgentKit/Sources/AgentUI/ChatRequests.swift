import AgentFiles
public import Observation

/// What the person chose in the ライブラリ window for the chat to take: an address to type ("@web",
/// "/weather") or a procedure to run with its inputs. The ライブラリ window leaves it here; ChatView
/// watches, and takes each one once.
@MainActor
@Observable
public final class ChatRequests {
    private(set) var address: String?
    private(set) var procedure: ProcedureRequest?

    public init() {}

    func requestAddress(_ address: String) {
        self.address = address
    }

    func takeAddress() -> String? {
        defer { address = nil }
        return address
    }

    /// - inputs: the values the person gave; a missing one takes the definition's default.
    func requestProcedure(_ definition: ProcedureDefinition, inputs: [String: String]) {
        procedure = ProcedureRequest(definition: definition, inputs: inputs)
    }

    func takeProcedure() -> ProcedureRequest? {
        defer { procedure = nil }
        return procedure
    }
}
