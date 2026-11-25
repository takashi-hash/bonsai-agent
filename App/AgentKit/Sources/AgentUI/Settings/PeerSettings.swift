import SwiftUI

/// The settings' 「ほかの Mac」 tab (PeerSettingsSection). It grows with the paired Macs and the
/// pairing panel, so it is the tab most likely to scroll inside its form.
struct PeerSettings: View {
    let peers: PeerService

    var body: some View {
        SettingsForm {
            PeerSettingsSection(peers: peers)
        }
    }
}
