import AgentFiles
import Testing

@testable import AgentUI

/// What the person chose in the ライブラリ window waits for the chat, which takes it once.
@MainActor
struct ChatRequestsTests {
    @Test func aChoiceWaitsForTheChatToTakeItOnce() {
        let requests = ChatRequests()
        let procedure = SampleDefinitions.procedure("monthly-report")

        requests.requestAddress("@web")
        requests.requestProcedure(procedure, inputs: ["folder": "reports/2026-09"])

        #expect(requests.procedure == ProcedureRequest(definition: procedure, inputs: ["folder": "reports/2026-09"]))
        #expect(requests.takeAddress() == "@web")
        #expect(requests.takeAddress() == nil)
        #expect(requests.takeProcedure()?.definition.name == "monthly-report")
        #expect(requests.takeProcedure() == nil)
    }
}
