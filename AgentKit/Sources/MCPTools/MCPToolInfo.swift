import ToolKit

/// One tool as its server lists it (`tools/list`): its name and words, the arguments its input
/// schema declares (their JSON type, description and allowed values are read; MCPToolSchema turns
/// them into the model's parameters), and whether the server marks it read-only
/// (`annotations.readOnlyHint`), which decides whether the person is asked before it runs.
public struct MCPToolInfo: Sendable, Equatable, Decodable {
    /// One argument of the input schema.
    public struct Property: Sendable, Equatable, Decodable {
        /// The JSON Schema type ("string", "integer", "number", "boolean", "object", "array"); nil
        /// when the schema does not say one. A type given as a list, or as `anyOf`/`oneOf` branches,
        /// reads as the one type among them besides "null" (an argument that may be left out), nil
        /// when there are several.
        public let type: String?
        public let description: String?
        /// The values the schema allows (`enum`, also on the branch the type came from), as text;
        /// empty when any value goes.
        public let allowedValues: [String]

        public init(type: String?, description: String? = nil, allowedValues: [String] = []) {
            self.type = type
            self.description = description
            self.allowedValues = allowedValues
        }

        private enum Keys: String, CodingKey {
            case type, description, anyOf, oneOf, allowed = "enum"
        }

        /// Lenient: a property that is not an object, or a type that is not one name, reads as no type.
        public init(from decoder: any Decoder) throws {
            guard let container = try? decoder.container(keyedBy: Keys.self) else {
                self.init(type: nil)
                return
            }
            var type = try? container.decodeIfPresent(String.self, forKey: .type)
            if type == nil, let names = try? container.decodeIfPresent([String].self, forKey: .type) {
                type = Self.single(names)
            }
            var allowed = Self.texts((try? container.decodeIfPresent([ToolArguments.Value].self, forKey: .allowed)) ?? nil)
            if type == nil {
                for key in [Keys.anyOf, .oneOf] {
                    guard let branches = try? container.decodeIfPresent([Property].self, forKey: key) else { continue }
                    // A branch without a type of its own (a `$ref`) is not "one type or null".
                    let types = branches.map(\.type)
                    if !types.contains(nil) { type = Self.single(types.compactMap { $0 }) }
                    if type != nil, allowed.isEmpty { allowed = branches.first { $0.type == type }?.allowedValues ?? [] }
                    break
                }
            }
            self.init(
                type: type, description: try? container.decodeIfPresent(String.self, forKey: .description),
                allowedValues: allowed)
        }

        /// `enum` entries as text, a null entry (a nullable enum) left out.
        private static func texts(_ values: [ToolArguments.Value]?) -> [String] {
            (values ?? []).filter { $0 != .null }.map(\.text)
        }

        /// The one name besides "null", or nil.
        private static func single(_ names: [String]) -> String? {
            let rest = names.filter { $0 != "null" }
            return rest.count == 1 ? rest[0] : nil
        }
    }

    public struct InputSchema: Sendable, Equatable, Decodable {
        public let properties: [String: Property]
        public let required: [String]

        public init(properties: [String: Property], required: [String] = []) {
            self.properties = properties
            self.required = required
        }

        private enum Keys: CodingKey {
            case properties, required
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            self.init(
                properties: try container.decodeIfPresent([String: Property].self, forKey: .properties) ?? [:],
                required: try container.decodeIfPresent([String].self, forKey: .required) ?? [])
        }
    }

    public let name: String
    public let title: String?
    public let description: String?
    public let inputSchema: InputSchema
    /// True when the server says the tool changes nothing (`annotations.readOnlyHint`).
    public let readOnly: Bool

    public init(name: String, title: String? = nil, description: String? = nil, inputSchema: InputSchema, readOnly: Bool = false) {
        self.name = name
        self.title = title
        self.description = description
        self.inputSchema = inputSchema
        self.readOnly = readOnly
    }

    private enum Keys: CodingKey {
        case name, title, description, inputSchema, annotations
    }

    private enum AnnotationKeys: CodingKey {
        case readOnlyHint
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        var readOnly = false
        if let annotations = try? container.nestedContainer(keyedBy: AnnotationKeys.self, forKey: .annotations) {
            readOnly = (try? annotations.decodeIfPresent(Bool.self, forKey: .readOnlyHint)) ?? false
        }
        self.init(
            name: try container.decode(String.self, forKey: .name),
            title: try container.decodeIfPresent(String.self, forKey: .title),
            description: try container.decodeIfPresent(String.self, forKey: .description),
            inputSchema: try container.decodeIfPresent(InputSchema.self, forKey: .inputSchema) ?? InputSchema(properties: [:]),
            readOnly: readOnly)
    }
}
