/// Whether each handover was asked for in peer mode.
actor PeerModes {
    private(set) var all: [Bool] = []

    func add(_ peerMode: Bool) {
        all.append(peerMode)
    }
}
