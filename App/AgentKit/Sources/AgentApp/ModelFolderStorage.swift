import AgentCore
import Foundation

/// Which folder the app loads the model from (docs/model-setup.md 1.): `$BONSAI_MODEL_DIR`, then the
/// folder the person chose on the setup screen (kept between launches), then the pack's folder in
/// the library's Models folder.
enum ModelFolderStorage {
    private static let key = "modelFolder"

    /// The standard Models folder: the library's (a copy of the app with its own BONSAI_LIBRARY has its own).
    static var models: URL { AgentConfig.standardModels(inLibrary: LibraryFolder.url) }

    static var folder: URL {
        if let folder = AgentConfig.modelDirectoryFromEnvironment { return folder }
        if let path = UserDefaults.standard.string(forKey: key) { return URL(fileURLWithPath: path) }
        return ModelPack.bonsai25.folder(in: models)
    }

    /// Remembers the folder the person chose; nil goes back to the standard place.
    static func save(_ chosen: URL?) {
        if let chosen {
            UserDefaults.standard.set(chosen.path, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
