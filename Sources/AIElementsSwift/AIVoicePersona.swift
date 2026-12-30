import SwiftUI

/// A host-supplied voice or persona option displayed in `AIVoiceSelector`.
public struct AIVoiceOption: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let accent: String?
    public let styleTags: [String]
    public let description: String?
    public let isAvailable: Bool

    public init(
        id: String,
        name: String,
        accent: String? = nil,
        styleTags: [String] = [],
        description: String? = nil,
        isAvailable: Bool = true
    ) {
        self.id = id
        self.name = name
        self.accent = accent
        self.styleTags = styleTags
        self.description = description
        self.isAvailable = isAvailable
    }
}

/// Pure, unit-testable filtering and tag extraction for `AIVoiceSelector`.
public enum AIVoiceCatalog {
    /// Returns unique style tags across `voices` in deterministic first-seen order.
    public static func availableTags(in voices: [AIVoiceOption]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for voice in voices {
            for tag in voice.styleTags {
                let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, seen.insert(trimmed.lowercased()).inserted else { continue }
                result.append(trimmed)
            }
        }
        return result
    }

    /// Filters voices by search query and optional style tag.
    public static func filter(
        _ voices: [AIVoiceOption],
        query: String = "",
        tag: String? = nil
    ) -> [AIVoiceOption] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedTag = tag?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return voices.filter { voice in
            if let normalizedTag, !normalizedTag.isEmpty {
                let matchesTag = voice.styleTags.contains { $0.lowercased() == normalizedTag }
                if !matchesTag { return false }
            }
            guard !trimmedQuery.isEmpty else { return true }
            let haystack = [
                voice.name,
                voice.accent ?? "",
                voice.description ?? "",
                voice.styleTags.joined(separator: " ")
            ]
            .joined(separator: " ")
            .lowercased()
            return haystack.contains(trimmedQuery)
        }
    }
}

/// Liquid Glass voice/persona catalog selector with style tag filters and
/// host-owned preview playback triggers.
public struct AIVoiceSelector: View {
    private let voices: [AIVoiceOption]
    private let selectedID: String
    private let previewingID: String?
    private let showsSearch: Bool
    private let onSelect: (String) -> Void
    private let onPreview: ((AIVoiceOption) -> Void)?

    @State private var query = ""
    @State private var selectedTag: String?
    @State private var previewTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        voices: [AIVoiceOption],
        selectedID: String,
        previewingID: String? = nil,
        showsSearch: Bool = true,
        onSelect: @escaping (String) -> Void,
        onPreview: ((AIVoiceOption) -> Void)? = nil
    ) {
        self.voices = voices
        self.selectedID = selectedID
        self.previewingID = previewingID
        self.showsSearch = showsSearch
        self.onSelect = onSelect
        self.onPreview = onPreview
    }

    private var tags: [String] {
        AIVoiceCatalog.availableTags(in: voices)
    }

    private var filteredVoices: [AIVoiceOption] {
        AIVoiceCatalog.filter(voices, query: query, tag: selectedTag)
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                if showsSearch {
                    HStack(spacing: 8) {
                        AIIcon(.search, size: 12)
                            .foregroundStyle(theme.muted)
                        TextField("Search voices or styles…", text: $query)
                            .aiPlainTextFieldStyle()
                            .font(.footnote)
                            .accessibilityLabel("Search voices")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
                }

                if !tags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            tagChip("All", isSelected: selectedTag == nil) {
                                selectedTag = nil
                            }
                            ForEach(tags, id: \.self) { tag in
                                tagChip(tag, isSelected: selectedTag == tag) {
                                    selectedTag = selectedTag == tag ? nil : tag
                                }
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    if filteredVoices.isEmpty {
                        Text("No matching voices")
                            .font(.footnote)
                            .foregroundStyle(theme.muted)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(filteredVoices) { voice in
                            voiceRow(voice)
                        }
                    }
                }
            }
            .padding(12)
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.16) : nil, value: selectedTag)
        .sensoryFeedback(.selection, trigger: selectedID)
        .sensoryFeedback(.selection, trigger: previewTrigger)
    }

    private func tagChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption2.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    private func voiceRow(_ voice: AIVoiceOption) -> some View {
        let isSelected = voice.id == selectedID
        let isPreviewing = voice.id == previewingID

        return HStack(spacing: 10) {
            if let onPreview {
                Button {
                    previewTrigger += 1
                    onPreview(voice)
                } label: {
                    AIIcon(isPreviewing ? .square : .music2, size: 13)
                        .foregroundStyle(isPreviewing ? theme.accent : theme.muted)
                        .frame(width: 32, height: 32)
                        .background(isPreviewing ? theme.accent.opacity(0.14) : theme.surface, in: Circle())
                        .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!voice.isAvailable)
                .accessibilityLabel(isPreviewing ? "Stop \(voice.name) preview" : "Preview \(voice.name)")
            }

            Button {
                guard voice.isAvailable else { return }
                onSelect(voice.id)
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(voice.name)
                                .font(.callout.weight(isSelected ? .semibold : .medium))
                            if let accent = voice.accent, !accent.isEmpty {
                                Text(accent)
                                    .font(.caption2)
                                    .foregroundStyle(theme.muted)
                            }
                        }
                        if let description = voice.description, !description.isEmpty {
                            Text(description)
                                .font(.caption)
                                .foregroundStyle(theme.muted)
                                .lineLimit(1)
                        }
                        if !voice.styleTags.isEmpty {
                            HStack(spacing: 4) {
                                ForEach(voice.styleTags.prefix(3), id: \.self) { tag in
                                    Text(tag)
                                        .font(.caption2)
                                        .foregroundStyle(theme.muted)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(theme.surface, in: Capsule())
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if isSelected {
                        AIIcon(.check, size: 13)
                            .foregroundStyle(theme.accent)
                    }
                }
                .padding(.vertical, 6)
                .padding(.trailing, 8)
                .frame(minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!voice.isAvailable)
            .accessibilityLabel("\(voice.name)\(voice.accent.map { ", \($0)" } ?? "")")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
        }
        .padding(.leading, onPreview == nil ? 10 : 2)
        .background(isSelected ? theme.surface : Color.clear, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isSelected ? theme.accent.opacity(0.35) : Color.clear, lineWidth: 1)
        )
        .opacity(voice.isAvailable ? 1.0 : 0.5)
    }
}

/// Visual activity state for `AIPersona`.
public enum AIPersonaState: String, Equatable, Hashable, Sendable, CaseIterable {
    case idle
    case listening
    case thinking
    case speaking

    public var label: String {
        switch self {
        case .idle: "Ready"
        case .listening: "Listening"
        case .thinking: "Thinking"
        case .speaking: "Speaking"
        }
    }

    public var isAnimated: Bool {
        self != .idle
    }
}

/// Animated, Reduce-Motion-safe Liquid Glass AI persona orb displaying voice
/// presence (`idle`, `listening`, `thinking`, `speaking`) and optional title.
public struct AIPersona: View {
    private let name: String?
    private let state: AIPersonaState
    private let size: CGFloat
    private let level: Double

    @State private var isPulsing = false
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        name: String? = nil,
        state: AIPersonaState = .idle,
        size: CGFloat = 72,
        level: Double = 0
    ) {
        self.name = name
        self.state = state
        self.size = max(size, 32)
        self.level = level.isFinite ? min(max(level, 0), 1) : 0
    }

    private var shouldAnimate: Bool {
        state.isAnimated && AIHIG.shouldAnimate(reduceMotion: reduceMotion)
    }

    private var orbScale: CGFloat {
        guard shouldAnimate else { return 1.0 }
        let base: CGFloat = isPulsing ? 1.06 : 0.96
        return base + CGFloat(level) * 0.08
    }

    public var body: some View {
        VStack(spacing: 8) {
            ZStack {
                if state.isAnimated {
                    Circle()
                        .stroke(orbTint.opacity(shouldAnimate && isPulsing ? 0.18 : 0.35), lineWidth: 2)
                        .frame(width: size * (shouldAnimate && isPulsing ? 1.32 : 1.12),
                               height: size * (shouldAnimate && isPulsing ? 1.32 : 1.12))
                        .accessibilityHidden(true)
                }

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [orbTint.opacity(0.85), orbTint.opacity(0.35), theme.surface],
                            center: .center,
                            startRadius: size * 0.08,
                            endRadius: size * 0.55
                        )
                    )
                    .frame(width: size, height: size)
                    .scaleEffect(orbScale)
                    .liquidGlassSurface(style: .clear, cornerRadius: size / 2)
                    .overlay(Circle().stroke(orbTint.opacity(0.45), lineWidth: 1))
                    .accessibilityHidden(true)
            }
            .frame(width: size * 1.36, height: size * 1.36)

            if let name, !name.isEmpty {
                VStack(spacing: 2) {
                    Text(name)
                        .font(.footnote.weight(.semibold))
                    Text(state.label)
                        .font(.caption2)
                        .foregroundStyle(theme.muted)
                }
            }
        }
        .task(id: shouldAnimate) {
            guard shouldAnimate else {
                isPulsing = false
                return
            }
            while !Task.isCancelled {
                withAnimation(.easeInOut(duration: 0.9)) {
                    isPulsing.toggle()
                }
                try? await Task.sleep(for: .milliseconds(900))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name ?? "Assistant") persona")
        .accessibilityValue(state.label)
    }

    private var orbTint: Color {
        switch state {
        case .idle: theme.muted
        case .listening: .blue
        case .thinking: .purple
        case .speaking: theme.accent
        }
    }
}

#if DEBUG
#Preview("Voice selector and persona orb") {
    VStack(spacing: 20) {
        HStack(spacing: 20) {
            AIPersona(name: "Nova", state: .listening, level: 0.4)
            AIPersona(name: "Nova", state: .speaking, level: 0.7)
            AIPersona(name: "Nova", state: .idle)
        }
        AIVoiceSelector(
            voices: [
                AIVoiceOption(id: "nova", name: "Nova", accent: "US English", styleTags: ["Warm", "Clear"], description: "Balanced conversational voice"),
                AIVoiceOption(id: "cedar", name: "Cedar", accent: "British", styleTags: ["Calm", "Narrative"], description: "Steady editorial delivery"),
                AIVoiceOption(id: "spark", name: "Spark", accent: "Australian", styleTags: ["Energetic", "Clear"], description: "Upbeat assistant tone")
            ],
            selectedID: "nova",
            previewingID: "cedar",
            onSelect: { _ in },
            onPreview: { _ in }
        )
    }
    .padding(24)
    .frame(width: 480)
}
#endif
