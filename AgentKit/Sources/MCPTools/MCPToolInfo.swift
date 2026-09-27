/// One tool as its server lists it (`tools/list`): its name and words, the arguments its input
/// schema declares (only their JSON type and description are read; MCPToolSchema turns them into
/// the model's parameters), and whether the server marks it read-only (`annotations.readOnlyHint`),
/// which decides whether the person is asked before it runs.
public struct MCPToolInfo: Sendable, Equatable, Decodable {
    /// One argument of the input schema.
    public struct Property: Sendable, Equatable, Decodable {
        /// The JSON Schema type ("string", "integer", "array", …); nil when the schema does not
        /// say one (none, or several).
        public let type: String?
        public let description: String?

        public init(type: String?, description: String? = nil) {
            self.type = type
            self.description = description
        }

        private enum Keys: CodingKey {
            case type, description
        }

        /// Lenient: a property that is not an object, or a type that is not one name, reads as no type.
        public init(from decoder: any Decoder) throws {
            guard let container = try? decoder.container(keyedBy: Keys.self) else {
                self.init(type: nil)
                return
            }
            self.init(
                type: try? container.decodeIfPresent(String.self, forKey: .type),
                description: try? container.decodeIfPresent(String.self, forKey: .description))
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
