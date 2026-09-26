/// One input of a procedure: "{key}" in a step stands for its value, the default when the person
/// gives none. A default may hold "{年月}" and "{日付}", never another input's "{key}".
public struct ProcedureInput: Sendable, Equatable {
    public let key: String
    public let defaultValue: String

    public init(key: String, defaultValue: String) {
        self.key = key
        self.defaultValue = defaultValue
    }
}
