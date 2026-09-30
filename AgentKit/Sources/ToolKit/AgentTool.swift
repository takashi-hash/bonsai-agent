/// A tool the agent can call. Implementations live in FileTools, WebTools, CommandTools (a command
/// from a definition file), MCPTools (an MCP server's tool) and Agents (ask_agent, use_skill).
///
/// Every active tool's name, description and parameters are sent to the model when a
/// conversation starts, and the model reads them at about 110 tokens/s on this Mac, so keep
/// descriptions to one short sentence (a tool that offers a list adds one short line per entry).
public protocol AgentTool: Sendable {
    /// The name the model calls. ASCII letters, digits, `_` and `-` only; unique among active tools.
    var name: String { get }

    /// A short label for people, shown in the chat. Defaults to `name`.
    var displayName: String { get }

    /// The SF Symbol shown in front of the call in the chat. Defaults to a wrench.
    var symbol: String { get }

    /// One short sentence saying what the tool does.
    var description: String { get }

    /// The arguments the model must or may pass.
    ///
    /// Name them so that alphabetical order is the order the model naturally writes them in, with
    /// the main required argument first (for example `path`, `start`, `stop`; not `path`, `offset`).
    /// The chat template re-renders tool calls with arguments sorted by name; when the model wrote
    /// them in another order, the two differ inside the assistant's message (the vendored library's
    /// message-alignment rule then keeps the generated form; matching keeps the plain path).
    /// AgentsTests checks the first-name rule for every tool the agents use.
    var parameters: [ToolParameter] { get }

    /// Runs the tool. The returned text goes back to the model.
    /// A thrown error also goes back to the model (as text), so it can try again or explain.
    func call(_ arguments: ToolArguments) async throws -> String
}

extension AgentTool {
    public var displayName: String { name }
    public var symbol: String { "wrench.and.screwdriver" }
}
