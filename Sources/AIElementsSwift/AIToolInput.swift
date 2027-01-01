import Foundation
import SwiftUI

/// What a tool was asked to do. A flat JSON object shows as labelled rows, with the exact JSON one tap away;
/// anything else shows as it was sent. Nothing is shortened, so people see all of what they approve.
public struct AIToolInput: View {
    /// One argument of a flat JSON object.
    public struct Field: Identifiable, Equatable, Sendable {
        public let name: String
        public let label: String
        /// `nil` when there is nothing to show: null, or empty text.
        public let value: String?
        public var id: String { name }
    }

    private let text: String
    private let fields: [Field]?
    @State private var showsRaw = false
    @Environment(\.aiElementsTheme) private var theme

    public init(_ text: String) {
        self.text = text
        self.fields = Self.fields(in: text)
    }

    public var body: some View {
        if let fields {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(fields) { field in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(field.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.muted)
                        if let value = field.value {
                            Text(verbatim: value).font(.callout).aiTextSelectionEnabled()
                        } else {
                            Text("None").font(.callout).italic().foregroundStyle(theme.muted)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
                DisclosureGroup(isExpanded: $showsRaw) {
                    raw.padding(.top, 6)
                } label: {
                    Text("Raw Input").font(.caption).foregroundStyle(theme.muted)
                }
                .aiDisclosureStyle()
            }
        } else {
            raw
        }
    }

    private var raw: some View {
        Text(verbatim: text)
            .font(.footnote.monospaced())
            .aiTextSelectionEnabled()
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The arguments in name order, or `nil` unless `text` is an object holding only text, numbers, true or
    /// false, and null.
    public static func fields(in text: String) -> [Field]? {
        guard let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              !object.isEmpty
        else { return nil }
        var fields: [Field] = []
        for (name, value) in object.sorted(by: { $0.key < $1.key }) {
            let shown: String?
            switch value {
            case let value as String: shown = value.isEmpty ? nil : value
            case let value as NSNumber:
                shown = CFGetTypeID(value) == CFBooleanGetTypeID() ? (value.boolValue ? "Yes" : "No") : value.stringValue
            case is NSNull: shown = nil
            default: return nil
            }
            fields.append(Field(name: name, label: label(for: name), value: shown))
        }
        // Two names that read the same would hide which is which.
        guard Set(fields.map(\.label)).count == fields.count else { return nil }
        return fields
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
