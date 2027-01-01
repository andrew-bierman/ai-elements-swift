import Foundation
import SwiftUI

/// What a tool was asked to do. A flat JSON object shows as labelled rows, with the exact text one tap away;
/// anything else shows as it was sent.
///
/// People approve what they read here, so nothing is shortened or reworded. Values come from the text itself, not
/// from a parsed copy, and input that rows could misrepresent stays raw: nested values, repeated names, hidden
/// characters, and space at the edges.
public struct AIToolInput: View {
    /// One argument of a flat JSON object.
    public struct Field: Identifiable, Equatable, Sendable {
        public let name: String
        public let label: String
        /// Text as it reads; numbers, true, false and null as they were written. Empty text, and text that looks
        /// like one of those, keeps its quotes.
        public let value: String
        public var id: String { name }
    }

    private let text: String
    private let fields: [Field]?
    private let warning: String?
    @State private var showsRaw = false
    @Environment(\.aiElementsTheme) private var theme

    public init(_ text: String) {
        fields = Self.fields(in: text)
        self.text = Self.revealingHiddenCharacters(in: text)
        if self.text != text {
            warning = "Contains hidden characters, shown here as codes."
        } else if Self.repeatsName(in: text) {
            warning = "A name appears more than once. The tool may use either value."
        } else {
            warning = nil
        }
    }

    public var body: some View {
        if let fields {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(fields) { field in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(field.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.muted)
                        Text(verbatim: field.value).font(.callout).aiTextSelectionEnabled()
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
                #if os(tvOS) || os(watchOS)
                raw
                #else
                DisclosureGroup(isExpanded: $showsRaw) {
                    raw.padding(.top, 6)
                } label: {
                    Text("Raw Input").font(.caption).foregroundStyle(theme.muted)
                }
                .aiDisclosureStyle()
                #endif
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if let warning {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                raw
            }
        }
    }

    private var raw: some View {
        Text(verbatim: text)
            .font(.footnote.monospaced())
            .aiTextSelectionEnabled()
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Reading the input

    /// The arguments in the order they were sent, or `nil` when rows could hide or misstate something.
    public static func fields(in text: String) -> [Field]? {
        guard let pairs = pairs(in: text), !pairs.isEmpty else { return nil }
        var fields: [Field] = []
        for pair in pairs {
            guard let name = decoded(pair.name), !name.isEmpty,
                  name.unicodeScalars.allSatisfy({ $0.isASCII && ($0.properties.isAlphabetic || "0123456789_-".unicodeScalars.contains($0)) }),
                  let value = shownValue(pair.value)
            else { return nil }
            fields.append(Field(name: name, label: label(for: name), value: value))
        }
        // Two names that read the same would hide which is which.
        guard Set(fields.map { $0.label.lowercased() }).count == fields.count else { return nil }
        return fields
    }

    private static func repeatsName(in text: String) -> Bool {
        guard let pairs = pairs(in: text) else { return false }
        return Set(pairs.map { decoded($0.name) }).count < pairs.count
    }

    /// The names and values of a flat JSON object exactly as written. A parser would drop repeated names and
    /// rewrite numbers, so it only checks here that the text is JSON.
    private static func pairs(in text: String) -> [(name: String, value: String)]? {
        guard (try? JSONSerialization.jsonObject(with: Data(text.utf8))) is [String: Any] else { return nil }
        var pairs: [(name: String, value: String)] = []
        var rest = Substring(text).drop { $0.isWhitespace }.dropFirst()
        while true {
            rest = rest.drop { $0.isWhitespace || $0 == "," }
            guard rest.first == "\"" else { break }
            let name = stringToken(at: rest)
            rest = rest[name.endIndex...].drop { $0.isWhitespace || $0 == ":" }
            let value: Substring
            switch rest.first {
            case "{", "[", nil: return nil
            case "\"": value = stringToken(at: rest)
            default: value = rest.prefix { !$0.isWhitespace && $0 != "," && $0 != "}" }
            }
            pairs.append((String(name), String(value)))
            rest = rest[value.endIndex...]
        }
        return rest.first == "}" ? pairs : nil
    }

    /// The quoted text at the start of `text`, with its quotes.
    private static func stringToken(at text: Substring) -> Substring {
        var isEscaped = false
        var index = text.unicodeScalars.index(after: text.startIndex)
        while index < text.endIndex {
            let scalar = text.unicodeScalars[index]
            index = text.unicodeScalars.index(after: index)
            if isEscaped {
                isEscaped = false
            } else if scalar == "\\" {
                isEscaped = true
            } else if scalar == "\"" {
                break
            }
        }
        return text[..<index]
    }

    private static func decoded(_ token: String) -> String? {
        try? JSONSerialization.jsonObject(with: Data(token.utf8), options: .fragmentsAllowed) as? String
    }

    private static func shownValue(_ token: String) -> String? {
        guard token.hasPrefix("\"") else { return token }
        guard let value = decoded(token), revealingHiddenCharacters(in: value) == value,
              value == value.trimmingCharacters(in: .whitespacesAndNewlines)
        else { return nil }
        let looksLikeAnotherType = value.isEmpty || value.hasPrefix("\"") || Double(value) != nil
            || ["true", "false", "null"].contains(value)
        return looksLikeAnotherType ? "\"\(value)\"" : value
    }

    // MARK: - Hidden characters

    /// Replaces characters that draw nothing, look like a plain space or reorder the text around them with a
    /// code such as `\u{200B}`.
    static func revealingHiddenCharacters(in text: String) -> String {
        var shown = String.UnicodeScalarView()
        var previous: Unicode.Scalar?
        for scalar in text.unicodeScalars {
            if isHidden(scalar, after: previous) {
                shown.append(contentsOf: "\\u{\(String(scalar.value, radix: 16, uppercase: true))}".unicodeScalars)
            } else {
                shown.append(scalar)
            }
            previous = scalar
        }
        return String(shown)
    }

    private static func isHidden(_ scalar: Unicode.Scalar, after previous: Unicode.Scalar?) -> Bool {
        if scalar == " " || scalar == "\n" || scalar == "\t" || scalar == "\u{3000}" { return false }
        // Emoji are built from these.
        if scalar == "\u{200D}" || scalar == "\u{FE0F}", let previous, !previous.isASCII,
           previous.properties.isEmoji || previous == "\u{FE0F}" {
            return false
        }
        switch scalar.properties.generalCategory {
        case .control, .format, .lineSeparator, .paragraphSeparator, .spaceSeparator, .privateUse, .unassigned: return true
        default: return scalar.properties.isDefaultIgnorableCodePoint || scalar == "\u{2800}"
        }
    }

    /// `channel_id` and `channelId` both read "Channel id".
    static func label(for name: String) -> String {
        var words = ""
        var previous: Character?
        for character in name {
            if character == "_" || character == "-" {
                words.append(" ")
            } else if character.isUppercase, let previous, previous.isLowercase {
                words.append(" ")
                words.append(contentsOf: character.lowercased())
            } else {
                words.append(character)
            }
            previous = character
        }
        let trimmed = words.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first else { return name }
        return first.uppercased() + trimmed.dropFirst()
    }
}

#if DEBUG
#Preview("Tool input") {
    AIToolInput("{\"channel\": \"#platform\", \"notify\": true, \"text\": \"The release is ready.\"}").padding(24)
}
#endif
