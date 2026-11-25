// swift-tools-version: 6.2
import PackageDescription

// AgentKit holds all of Bonsai Agent's code. The Xcode app target is only a shell around AgentApp.
//
// Layers, bottom to top. A target may depend only on targets in a LOWER layer:
//
//   3  AgentApp, AgentEval, BonsaiBench   the app / agent evaluation / speed check
//   2  Agents, AgentUI, EvalKit           the assistant and its child agents / screens / evaluation machinery
//   1  AgentCore, FileTools, WebTools,    model and conversation / file tools / web tools /
//      CommandTools, MCPTools, PeerLink   command-line tools and MCP servers' tools from definition files /
//                                         pairing with and talking to another Mac
//   0  ToolKit, DocumentFixtures,         tool contract / sample documents for tests and evals /
//      AgentFiles                         agent and skill definition files
//
// Only AgentCore may use outside packages (MLX, tokenizer).
// Both rules are checked at the bottom of this file: a violation stops the package from loading.

let package = Package(
    name: "AgentKit",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "AgentApp", targets: ["AgentApp"]),
        .executable(name: "AgentEval", targets: ["AgentEval"]),
        .executable(name: "BonsaiBench", targets: ["BonsaiBench"]),
    ],
    dependencies: [
        // mlx-swift-lm with Bonsai 2 support (PR #630), vendored unchanged; see Vendor/README.md.
        // No traits: keeps the FoundationModels bridge and xgrammar out of the build.
        .package(path: "../Vendor/mlx-swift-lm", traits: []),
        .package(url: "https://github.com/huggingface/swift-transformers", from: "1.3.0"),
    ],
    targets: [
        // 0
        .target(name: "ToolKit"),
        .target(name: "DocumentFixtures"),
        .target(name: "AgentFiles"),
        // 1
        .target(name: "FileTools", dependencies: ["ToolKit"]),
        .target(name: "WebTools", dependencies: ["ToolKit"]),
        .target(name: "CommandTools", dependencies: ["ToolKit", "AgentFiles"]),
        .target(name: "MCPTools", dependencies: ["ToolKit", "AgentFiles"]),
        // System frameworks (Network, Security, CryptoKit, CommonCrypto), and ToolKit only for the
        // note brackets (NoteBrackets) in received files' names and the timed wait for Bonjour's
        // first list (AsyncSequence.first(within:)); no UI and no agent.
        .target(name: "PeerLink", dependencies: ["ToolKit"]),
        .target(
            name: "AgentCore",
            dependencies: [
                "ToolKit",
                "AgentFiles",
                .product(name: "MLXLLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
                .product(name: "Tokenizers", package: "swift-transformers"),
            ],
            // Imports are internal unless written `public import`, so MLX and tokenizer types
            // cannot appear in AgentCore's public API (and from there leak into the UI).
            swiftSettings: [.enableUpcomingFeature("InternalImportsByDefault")]
        ),
        // 2
        .target(
            name: "Agents", dependencies: ["AgentCore", "FileTools", "WebTools", "CommandTools", "MCPTools", "ToolKit", "AgentFiles"],
            // The agents and skills that come with the app, in the same layout as the person's folder.
            resources: [.copy("BuiltIn")]),
        .target(
            name: "AgentUI", dependencies: ["AgentCore", "PeerLink", "ToolKit", "AgentFiles"],
            // As in AgentCore: imports are internal unless written `public import`, so the public API
            // says which modules it shows.
            swiftSettings: [.enableUpcomingFeature("InternalImportsByDefault")]),
        // PeerLink only for where the files another Mac sends land (ReceivedFolder), the names they
        // get (NameCleaner) and its limits, so a scenario's scripted Mac matches the app.
        .target(
            name: "EvalKit", dependencies: ["AgentCore", "FileTools", "WebTools", "PeerLink", "ToolKit", "DocumentFixtures", "AgentFiles"]),
        // 3
        .target(
            name: "AgentApp",
            dependencies: ["Agents", "AgentUI", "AgentCore", "FileTools", "WebTools", "MCPTools", "PeerLink", "ToolKit", "AgentFiles"]),
        .executableTarget(name: "AgentEval", dependencies: ["Agents", "EvalKit", "AgentCore", "MCPTools", "ToolKit", "AgentFiles"]),
        .executableTarget(name: "BonsaiBench", dependencies: ["EvalKit", "AgentCore", "ToolKit"]),

        // Unit tests: no model, a few seconds.
        .testTarget(name: "ToolKitTests", dependencies: ["ToolKit"]),
        .testTarget(name: "AgentFilesTests", dependencies: ["AgentFiles"]),
        .testTarget(name: "AgentCoreTests", dependencies: ["AgentCore", "ToolKit"]),
        .testTarget(name: "FileToolsTests", dependencies: ["FileTools", "ToolKit", "DocumentFixtures"]),
        .testTarget(name: "WebToolsTests", dependencies: ["WebTools", "ToolKit", "DocumentFixtures"]),
        .testTarget(name: "CommandToolsTests", dependencies: ["CommandTools", "ToolKit", "AgentFiles"]),
        .testTarget(
            name: "MCPToolsTests", dependencies: ["MCPTools", "ToolKit", "AgentFiles"],
            // The stand-in server the tests start (found from #filePath, not a resource).
            exclude: ["Support/fake_mcp_server.py"]),
        .testTarget(name: "PeerLinkTests", dependencies: ["PeerLink"]),
        .testTarget(name: "AgentsTests", dependencies: ["Agents", "AgentCore", "FileTools", "MCPTools", "ToolKit", "AgentFiles"]),
        .testTarget(
            name: "AgentUITests", dependencies: ["AgentUI", "AgentCore", "PeerLink", "ToolKit", "AgentFiles"],
            // Conversations saved by earlier builds (found from #filePath, not resources).
            exclude: ["Support/conversation-2026-11.json", "Support/conversation-asked-2026-11.json"]),
        .testTarget(name: "AgentAppTests", dependencies: ["AgentApp", "AgentUI", "AgentCore", "PeerLink", "AgentFiles"]),
        // Agents (the same layer as EvalKit) only for ScenarioDatasetTests, which checks the scenario
        // files against the tools the shipped agents have.
        .testTarget(name: "EvalKitTests", dependencies: ["EvalKit", "Agents", "AgentCore", "FileTools", "ToolKit", "AgentFiles"]),
    ]
)

// MARK: - Dependency guard (rules in the table at the top)

let layerOf: [String: Int] = [
    "ToolKit": 0, "DocumentFixtures": 0, "AgentFiles": 0,
    "AgentCore": 1, "FileTools": 1, "WebTools": 1, "CommandTools": 1, "MCPTools": 1, "PeerLink": 1,
    "Agents": 2, "AgentUI": 2, "EvalKit": 2,
    "AgentApp": 3, "AgentEval": 3, "BonsaiBench": 3,
]
let mayUseOutsidePackages: Set<String> = ["AgentCore"]

for target in package.targets where !target.isTest {
    guard let layer = layerOf[target.name] else {
        fatalError("Package.swift: add \"\(target.name)\" to layerOf with its layer number")
    }
    for dependency in target.dependencies {
        switch dependency {
        case .targetItem(let name, _), .byNameItem(let name, _):
            guard let dependencyLayer = layerOf[name] else {
                fatalError("Package.swift: add \"\(name)\" to layerOf with its layer number")
            }
            if dependencyLayer >= layer {
                fatalError(
                    "依存の向きの違反: \(target.name)（層\(layer)）→ \(name)（層\(dependencyLayer)）。"
                        + "依存できるのは下の層だけです")
            }
        case .productItem(let name, let packageName, _, _):
            if !mayUseOutsidePackages.contains(target.name) {
                fatalError(
                    "外部パッケージの違反: \(target.name) → \(packageName ?? "?")/\(name)。"
                        + "外部パッケージを使えるのは AgentCore だけです")
            }
        @unknown default:
            fatalError("Package.swift: unknown dependency kind in \(target.name)")
        }
    }
}
