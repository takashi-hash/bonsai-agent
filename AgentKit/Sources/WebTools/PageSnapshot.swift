import Foundation

/// What the snapshot script read from a page.
struct PageSnapshot: Equatable {
    struct Element: Equatable {
        let ref: String
        /// link, button, textbox, select, checkbox or radio.
        let kind: String
        let label: String
        /// Pressing it sends a form (POST), which the person is asked about first.
        let submitsForm: Bool
    }

    let title: String
    let url: String
    let text: String
    let elements: [Element]
    /// How many elements the page has; only the first ones are numbered.
    let total: Int

    /// Reads the script's result; nil when it is not what the script returns.
    init?(_ value: Any?) {
        guard let object = value as? [String: Any] else { return nil }
        title = object["title"] as? String ?? ""
        url = object["url"] as? String ?? ""
        text = object["text"] as? String ?? ""
        total = object["total"] as? Int ?? 0
        elements = (object["elements"] as? [[String: Any]] ?? []).compactMap { element in
            guard let ref = element["ref"] as? String else { return nil }
            return Element(
                ref: ref, kind: element["kind"] as? String ?? "", label: element["label"] as? String ?? "",
                submitsForm: element["submitsForm"] as? Bool ?? false)
        }
    }
}
