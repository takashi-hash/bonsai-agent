import Foundation
import Testing

@testable import AgentApp

/// Where a copy of the app keeps what is its own.
struct LibraryFolderTests {
    /// Two copies with different library folders (BONSAI_LIBRARY) keep their keys for other Macs
    /// apart; one folder written two ways is one. The name starts with what the uninstall help
    /// tells the person to look for in Keychain Access.
    @Test func eachLibraryFolderHasAKeychainServiceOfItsOwn() {
        let standard = LibraryFolder.keychainService(for: URL(filePath: "/Users/a/Library/Application Support/BonsaiAgent"))
        let copy = LibraryFolder.keychainService(for: URL(filePath: "/Users/a/BonsaiAgent-test"))

        #expect(standard != copy)
        #expect(copy == LibraryFolder.keychainService(for: URL(filePath: "/Users/a/tmp/../BonsaiAgent-test/")))
        #expect(standard.hasPrefix("Bonsai Agent") && copy.hasPrefix("Bonsai Agent"))
    }
}
