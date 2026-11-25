public import SwiftUI

/// The settings window (⌘,): a toolbar tab for each part, as Mac settings windows have, each its own
/// view in a SettingsForm (which sizes it): GeneralSettings, ApprovalSettings, PeerSettings and
/// DataSettings. A tab is one `Tab` line here. Its value is what remembers it as the last one
/// chosen, so it stays the same once the app has shipped.
public struct SettingsView: View {
    private let modelSetup: ModelSetup
    private let peers: PeerService
    /// The tab chosen last, so the window opens where the person left it.
    @AppStorage("settings.tab") private var tab = "general"

    public init(modelSetup: ModelSetup, peers: PeerService) {
        self.modelSetup = modelSetup
        self.peers = peers
    }

    public var body: some View {
        TabView(selection: $tab) {
            Tab("一般", systemImage: "gearshape", value: "general") { GeneralSettings(modelSetup: modelSetup) }
            Tab("確認", systemImage: "checkmark.shield", value: "approvals") { ApprovalSettings() }
            Tab("ほかの Mac", systemImage: "desktopcomputer.and.macbook", value: "peers") { PeerSettings(peers: peers) }
            Tab("データ", systemImage: "internaldrive", value: "data") { DataSettings() }
        }
    }
}
