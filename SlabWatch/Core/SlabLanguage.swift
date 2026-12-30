import Foundation

// A slab's language, and the tag at the end of the card's name:
// English = no tag, Japanese = " (JP)", Chinese = " (CN)", Korean = " (KR)". One tag at most.
public enum SlabLanguage: String, CaseIterable, Equatable {
    case english
    case japanese
    case chinese
    case korean

    // the word on screen, and the value saved and sent
    public var words: String {
        switch self {
        case .english: return "English"
        case .japanese: return "Japanese"
        case .chinese: return "Chinese"
        case .korean: return "Korean"
        }
    }

    public var value: String {
        return words
    }

    // the tag at the end of the card's name ("" for English)
    public var tag: String {
        switch self {
        case .english: return ""
        case .japanese: return "(JP)"
        case .chinese: return "(CN)"
        case .korean: return "(KR)"
        }
    }

    static let taggedLanguages: [SlabLanguage] = [.japanese, .chinese, .korean]

    // a saved language value -> the language; nil when empty or not one of the four
    public static func fromValue(_ text: String) -> SlabLanguage? {
        let lower = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.isEmpty {
            return nil
        }
        if lower.contains("japan") || lower == "jp" || lower == "jpn" {
            return .japanese
        }
        if lower.contains("chinese") || lower == "cn" || lower == "chn" {
            return .chinese
        }
        if lower.contains("korea") || lower == "kr" || lower == "kor" {
            return .korean
        }
        if lower.contains("english") || lower == "en" || lower == "eng" {
            return .english
        }
        return nil
    }

    // the tag at the end of a name -> its language; nil when the name has no tag
    public static func fromName(_ name: String) -> SlabLanguage? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        for language in taggedLanguages {
            if trimmed.hasSuffix(language.tag) {
                return language
            }
        }
        return nil
    }

    // a saved slab's language: its saved value, else its name's tag, else English (slabs from 1.0 / 1.1 kept
    // Japanese only as " (JP)" in the name)
    public static func of(savedValue: String, cardName: String) -> SlabLanguage {
        if let saved = fromValue(savedValue) {
            return saved
        }
        if let tagged = fromName(cardName) {
            return tagged
        }
        return .english
    }

    // the name without any language tag
    public static func untagged(_ name: String) -> String {
        var text = name.trimmingCharacters(in: .whitespaces)
        var removed = true
        while removed {
            removed = false
            for language in taggedLanguages {
                if text.hasSuffix(language.tag) {
                    text = String(text.dropLast(language.tag.count)).trimmingCharacters(in: .whitespaces)
                    removed = true
                }
            }
        }
        return text
    }

    // the name with exactly this language's tag (none for English); an empty name stays empty
    public static func tagged(_ name: String, _ language: SlabLanguage) -> String {
        let plain = untagged(name)
        if plain.isEmpty || language.tag.isEmpty {
            return plain
        }
        return plain + " " + language.tag
    }
}
