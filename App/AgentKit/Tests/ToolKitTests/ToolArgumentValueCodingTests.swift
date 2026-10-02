import Foundation
import Testing
import ToolKit

/// Traces store arguments as plain JSON values.
struct ToolArgumentValueCodingTests {
    @Test func encodesAsPlainJSONAndDecodesBack() throws {
        let values: [String: ToolArguments.Value] = [
            "s": .string("a"), "i": .integer(3), "n": .number(1.5), "b": .boolean(true), "z": .null,
            "o": .object(["k": .array([.integer(1), .string("x"), .null])]),
        ]
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let json = String(decoding: try encoder.encode(values), as: UTF8.self)
        #expect(json == #"{"b":true,"i":3,"n":1.5,"o":{"k":[1,"x",null]},"s":"a","z":null}"#)
        #expect(try JSONDecoder().decode([String: ToolArguments.Value].self, from: Data(json.utf8)) == values)
    }
}
