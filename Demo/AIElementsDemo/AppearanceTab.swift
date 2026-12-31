import SwiftUI
import AIElementsSwift

struct AppearanceTab: View {
    @Binding var presetRaw: String
    @Binding var densityRaw: String
    @Binding var appearanceRaw: String

    private var preset: AIThemePreset { AIThemePreset(rawValue: presetRaw) ?? .standard }
    private var density: AIDensity { AIDensity(rawValue: densityRaw) ?? .comfortable }
    private var appearance: DemoAppearance { DemoAppearance(rawValue: appearanceRaw) ?? .system }
    private var theme: AIElementsTheme { AIElementsTheme.preset(preset, density: density) }

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                themeSection
                controlsSection
                previewSection
                aboutSection
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .demoReadableWidth(680)
        }
        .navigationTitle("Appearance")
    }

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Theme preset")
                .font(.headline)
            Text("Presets map to AIElementsTheme tokens: surfaces, borders, accent, muted text, corner radius, and hit targets.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            VStack(spacing: 8) {
                ForEach(AIThemePreset.allCases) { option in
                    presetRow(option)
                }
            }
        }
    }

    private func presetRow(_ option: AIThemePreset) -> some View {
        let isSelected = option == preset
        let swatch = AIElementsTheme.preset(option, density: density)
        return Button {
            presetRaw = option.rawValue
        } label: {
            HStack(spacing: 12) {
                HStack(spacing: 3) {
                    Circle().fill(swatch.surface).frame(width: 14, height: 14)
                    Circle().fill(swatch.border).frame(width: 14, height: 14)
                    Circle().fill(swatch.accent).frame(width: 14, height: 14)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.label)
                        .font(.subheadline.weight(.semibold))
                    Text(option.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.secondary.opacity(isSelected ? 0.16 : 0.07), in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Color.accentColor.opacity(0.55) : Color.secondary.opacity(0.18), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Density")
                    .font(.headline)
                Picker("Density", selection: $densityRaw) {
                    ForEach(AIDensity.allCases) { option in
                        Text(option.label).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Text(densityDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Appearance")
                    .font(.headline)
                Picker("Appearance", selection: $appearanceRaw) {
                    ForEach(DemoAppearance.allCases) { option in
                        Text(option.label).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }

    private var densityDescription: String {
        switch density {
        case .compact: return "Tighter padding and spacing for dense inspectors."
        case .comfortable: return "Default spacing that follows the system."
        case .spacious: return "Roomier cards and larger corner radii."
        }
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Live preview")
                .font(.headline)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    swatch("Surface", theme.surface)
                    swatch("Border", theme.border)
                    swatch("Accent", theme.accent)
                    swatch("Muted", theme.muted)
                }
                AIMessage(
                    role: .assistant,
                    metadata: AIMessageMetadata(author: "AI Elements", modelName: "Nova 4"),
                    surfaceStyle: .glass
                ) {
                    Text("Theme tokens flow through every component — messages, prompts, tools, and cards.")
                        .font(.callout)
                }
                AIMessage(role: .user) {
                    Text("Show me the current preset.").font(.callout)
                }
                AICodeBlock(
                    "AIMessage(role: .assistant, surfaceStyle: .glass) {\n    Text(\"Hello\")\n}",
                    language: .swift,
                    title: "Hello.swift",
                    showsLineNumbers: false
                )
            }
            .padding(14)
            .background(.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private func swatch(_ label: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 8)
                .fill(color)
                .frame(height: 28)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25), lineWidth: 0.5))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("About")
                .font(.headline)
            VStack(alignment: .leading, spacing: 6) {
                infoRow("App", "AI Elements Demo \(appVersion)")
                infoRow("Library", "AIElementsSwift · \(AIComponentCatalogRegistry.allComponents.count) cataloged components")
                infoRow("Bundle", "com.biermancollective.ai-elements.demo")
                infoRow("Theme", "\(preset.label) · \(density.label)")
            }
            Link(destination: DemoData.repoURL) {
                Label("github.com/andrew-bierman/ai-elements-swift", systemImage: "link")
                    .font(.footnote.weight(.medium))
            }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .leading)
            Text(value)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }
}
