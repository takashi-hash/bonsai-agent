import Foundation

/// Writes a new definition's file into the person's folder at its place (DefinitionKind), never
/// over a file that is there: the ライブラリ window's forms write through here.
public enum DefinitionWriter {
    public enum Failure: Error, CustomStringConvertible, Equatable {
        /// A file of that kind and name is already there.
        case exists(String)
        case cannotWrite(String)

        public var description: String {
            switch self {
            case .exists(let path): "\(path) は既にあります。別の名前にするか、そのファイルを直してください"
            case .cannotWrite(let reason): "書けませんでした: \(reason)"
            }
        }
    }

    /// - Returns: the file it wrote.
    public static func write(_ definition: some DefinitionFile, into root: URL) throws -> URL {
        let kind = type(of: definition).kind
        do {
            // The name is the file's path: only a checked one may leave the folder's place.
            try DefinitionLimits.checkName(definition.name)
        } catch {
            throw Failure.cannotWrite("\(error)")
        }
        let file = kind.file(named: definition.name, in: root)
        guard !FileManager.default.fileExists(atPath: file.path) else { throw Failure.exists(kind.relativePath(named: definition.name)) }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try definition.fileText.write(to: file, atomically: true, encoding: .utf8)
        } catch {
            throw Failure.cannotWrite(error.localizedDescription)
        }
        return file
    }
}
