import AppKit

/// How a file is turned into text, decided by its extension. Formats are handled behind the tools,
/// so the model sees one read tool and one create tool for all of them.
enum DocumentKind: Equatable {
    case plainText
    case richText(NSAttributedString.DocumentType)
    case pdf
    case image
    case unsupported(hint: String)

    init(_ url: URL) {
        switch url.pathExtension.lowercased() {
        case "docx": self = .richText(.officeOpenXML)
        case "doc": self = .richText(.docFormat)
        case "rtf": self = .richText(.rtf)
        case "odt": self = .richText(.openDocument)
        case "html", "htm": self = .richText(.html)
        case "pdf": self = .pdf
        case "png", "jpg", "jpeg", "heic", "tif", "tiff", "gif", "bmp": self = .image
        case "xlsx", "xls", "numbers":
            self = .unsupported(hint: "表計算のファイルは読めません。CSV で保存し直すと読めます")
        case "pages", "key", "pptx", "ppt", "zip", "dmg", "app":
            self = .unsupported(hint: "PDF かテキストで保存し直すと読めます")
        default: self = .plainText
        }
    }

    /// Plain text can be edited in place without losing anything.
    var isEditable: Bool { self == .plainText }

    /// Whether text comes out quickly. Images need OCR, which is too slow to do for every file in a search.
    var hasFastText: Bool {
        switch self {
        case .plainText, .richText, .pdf: true
        case .image, .unsupported: false
        }
    }
}
