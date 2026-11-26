import Foundation

/// The marks that mean something to Bonsai 2.5's chat template (the same as Bonsai 2's): `<|im_start|>`, `<|im_end|>`,
/// `<think>`, `<tool_call>`, `<tool_response>` and the rest of its tokenizer's added tokens (the
/// pack's tokenizer.json, fixed by its checksum in ModelPack). The template renders the history to
/// one string and the tokenizer (swift-transformers) cuts every added token out of it before
/// anything else, so a mark inside a page, a file, a tool's result or a child's answer is read as
/// the mark itself: it could end the turn it is in and start one the person never wrote. A
/// conversation hands the model every text through `neutralized` first: each message (with what
/// the app put in front of it) and each tool's result.
enum TemplateTokens {
    /// tokenizer.json's `added_tokens`, special or not (the tokenizer cuts out both).
    static let marks = [
        "<|endoftext|>", "<|im_start|>", "<|im_end|>", "<|object_ref_start|>", "<|object_ref_end|>", "<|box_start|>",
        "<|box_end|>", "<|quad_start|>", "<|quad_end|>", "<|vision_start|>", "<|vision_end|>", "<|vision_pad|>",
        "<|image_pad|>", "<|video_pad|>", "<tool_call>", "</tool_call>", "<|fim_prefix|>", "<|fim_middle|>",
        "<|fim_suffix|>", "<|fim_pad|>", "<|repo_name|>", "<|file_sep|>", "<tool_response>", "</tool_response>",
        "<think>", "</think>", "<|audio_start|>", "<|audio_end|>", "<tts_pad>", "<tts_text_bos>", "<tts_text_eod>",
        "<tts_text_bos_single>", "<|audio_pad|>",
    ]

    /// Put after the `<` of a mark: it looks the same on screen, and the tokenizer reads the mark as
    /// ordinary characters.
    private static let breaker = "\u{200B}"

    /// `text` with every mark broken. Matched code unit by code unit, as the tokenizer matches: a
    /// mark whose `>` has a combining mark put on it is still a mark to the tokenizer.
    static func neutralized(_ text: String) -> String {
        guard text.unicodeScalars.contains("<") else { return text }
        return marks.reduce(text) { text, mark in
            text.replacingOccurrences(of: mark, with: "<" + breaker + mark.dropFirst(), options: .literal)
        }
    }
}
