import AgentFiles
import Foundation

/// "{key}" in a step stands for an input's value: the definition's default, or what the person gave
/// for this run. "{年月}" and "{日付}" stand for today, in the inputs' values as well as in the steps
/// (a default output name is usually "月次報告-{年月}.docx"); an input declared with one of those
/// names takes their place, so a definition can let the person choose the month.
enum ProcedurePlaceholders {
    /// The values of one run, with every placeholder inside them already resolved.
    static func values(for inputs: [ProcedureInput], given: [String: String]) -> [String: String] {
        let now = Date()
        let dates = [
            ProcedureDefinition.monthPlaceholder: format("yyyy-MM", now), ProcedureDefinition.dayPlaceholder: format("yyyy-MM-dd", now),
        ]
        var values = dates
        for input in inputs {
            values[input.key] = fill(given[input.key] ?? input.defaultValue, with: dates)
        }
        return values
    }

    static func fill(_ step: ProcedureStep, with values: [String: String]) -> ProcedureStep {
        switch step {
        case .collect(let pattern): .collect(pattern: fill(pattern, with: values))
        case .askEachFile(let request): .askEachFile(request: fill(request, with: values))
        case .combine(let request): .combine(request: fill(request, with: values))
        case .askAgent(let name, let request): .askAgent(name: name, request: fill(request, with: values))
        case .write(let path): .write(path: fill(path, with: values))
        case .check(let contains): .check(contains: contains.map { fill($0, with: values) })
        case .verify(let requirement): .verify(requirement: fill(requirement, with: values))
        }
    }

    static func fill(_ text: String, with values: [String: String]) -> String {
        values.reduce(text) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }

    /// Western digits and the Gregorian year whatever the Mac's locale (a Japanese-calendar locale
    /// would write the era's year), in the person's time zone.
    private static func format(_ pattern: String, _ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}
