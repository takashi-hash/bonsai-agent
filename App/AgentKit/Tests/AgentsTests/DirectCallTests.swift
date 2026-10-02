import Testing

@testable import Agents

/// "@name …" is for a child agent, "/name …" for a skill (a skill alone counts); anything else is not a call.
struct DirectCallTests {
    @Test(arguments: [
        ("@web 明日の横浜の天気", DirectCall.agent("web", task: "明日の横浜の天気")),
        ("/weather 明日の横浜", .skill("weather", task: "明日の横浜")),
        ("/weekly-report", .skill("weekly-report", task: "")),
        ("@web", nil),
        ("@", nil),
        ("/", nil),
        ("こんにちは", nil),
    ] as [(String, DirectCall?)])
    func reads(message: String, call: DirectCall?) {
        #expect(DirectCall(message) == call)
    }
}
