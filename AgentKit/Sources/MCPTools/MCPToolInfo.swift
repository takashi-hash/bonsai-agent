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

        /// A branch of `anyOf`/`oneOf`: its one type and allowed values, read leniently.
        private struct Branch: Decodable {
            let type: String?
            let allowed: [AllowedValue]?

            private enum Keys: String, CodingKey {
                case type, allowed = "enum"
            }

            init(from decoder: any Decoder) throws {
                let container = try decoder.container(keyedBy: Keys.self)
                type = try? container.decodeIfPresent(String.self, forKey: .type)
                allowed = try? container.decodeIfPresent([AllowedValue].self, forKey: .allowed)
            }
        }

        /// An `enum` entry, whatever its JSON type, as text.
        private struct AllowedValue: Decodable {
            let text: String

            init(from decoder: any Decoder) throws {
                let container = try decoder.singleValueContainer()
                if let value = try? container.decode(String.self) {
                    text = value
                } else if let value = try? container.decode(Int.self) {
                    text = "\(value)"
                } else if let value = try? container.decode(Double.self) {
                    text = "\(value)"
                } else {
                    text = "\(try container.decode(Bool.self))"
                }
            }
        }

        /// Lenient: a property that is not an object, or a type that is not one name, reads as no type.
        public init(from decoder: any Decoder) throws {
            guard let container = try? decoder.container(keyedBy: Keys.self) else {
                self.init(type: nil)
                return
            }
            var type = try? container.decodeIfPresent(String.self, forKey: .type)
            var allowed = (try? container.decodeIfPresent([AllowedValue].self, forKey: .allowed)) ?? []
            if type == nil, let names = try? container.decodeIfPresent([String].self, forKey: .type) {
                type = Self.single(names)
            }
            if type == nil {
                for key in [Keys.anyOf, .oneOf] {
                    guard let branches = try? container.decodeIfPresent([Branch].self, forKey: key) else { continue }
                    type = Self.single(branches.compactMap(\.type))
                    if type != nil, allowed.isEmpty {
                        allowed = branches.first { $0.type == type }?.allowed ?? []
                    }
                    if type != nil { break }
                }
            }
            self.init(
                type: type, description: try? container.decodeIfPresent(String.self, forKey: .description),
                allowedValues: allowed.map(\.text))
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
