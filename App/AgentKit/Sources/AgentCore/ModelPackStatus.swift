public import Foundation

/// Whether a folder holds a pack the app can load: every file there at its size, and the config
/// naming the pack's model. Reads file sizes only, so it takes no time; the contents are checked
/// once, after a download (ModelDownload).
public enum ModelPackStatus: Sendable, Equatable {
    case ready
    /// None of the files is there (or the folder is not).
    case missing
    /// Some files are there, not all of them at their size.
    case incomplete([Shortfall])
    /// The folder holds another model (its config's `model_type`).
    case otherModel(String)

    public enum Shortfall: Sendable, Equatable {
        case absent(String)
        case wrongSize(String, have: Int64, need: Int64)
    }

    public static func check(_ folder: URL, for pack: ModelPack) -> ModelPackStatus {
        let sizes = pack.files.map { size(of: folder.appending(path: $0.name)) }
        guard sizes.contains(where: { $0 != nil }) else { return .missing }
        if let type = modelType(in: folder.appending(path: "config.json")), type != pack.modelType {
            return .otherModel(type)
        }
        let shortfalls = zip(pack.files, sizes).compactMap { file, size -> Shortfall? in
            guard let size else { return .absent(file.name) }
            return size == file.size ? nil : .wrongSize(file.name, have: size, need: file.size)
        }
        return shortfalls.isEmpty ? .ready : .incomplete(shortfalls)
    }

    /// One line for people: what is wrong with the folder.
    public var summary: String {
        switch self {
        case .ready:
            "使えます"
        case .missing:
            "モデルがありません"
        case .otherModel(let type):
            "このフォルダは別のモデルです（\(type)）"
        case .incomplete(let shortfalls):
            // In words for people; the file names stay in brackets for whoever helps them.
            shortfalls.map { shortfall in
                switch shortfall {
                case .absent(let name):
                    "モデルのファイルが足りません（\(name)）"
                case .wrongSize(let name, let have, let need) where have < need:
                    "モデルのファイルが途中までしかありません（\(name)、\(have.formatted(.byteCount(style: .file))) / \(need.formatted(.byteCount(style: .file)))）"
                case .wrongSize(let name, _, _):
                    "モデルのファイルの大きさが違います（\(name)）"
                }
            }.joined(separator: "。")
        }
    }

    private static func size(of file: URL) -> Int64? {
        guard let values = try? file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]), values.isRegularFile == true
        else { return nil }
        return Int64(values.fileSize ?? 0)
    }

    private static func modelType(in config: URL) -> String? {
        guard let data = try? Data(contentsOf: config),
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return object["model_type"] as? String
    }
}
