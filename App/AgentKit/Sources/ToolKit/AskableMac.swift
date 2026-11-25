/// A paired Mac a tool may ask (MacAsking): how the agent names it and what identifies it.
public struct AskableMac: Sendable, Equatable {
    /// Its device id: what identifies it, whatever it is called.
    public let id: String
    /// How the agent names it, as the person does in the composer: "mac:Studio" (spaces in its name
    /// become "-"). Made from the name the other Mac gave, so it is that Mac's text.
    public let handle: String
    /// The name it gave when pairing, for the person (the request's card).
    public let name: String

    public init(id: String, handle: String, name: String) {
        self.id = id
        self.handle = handle
        self.name = name
    }
}
