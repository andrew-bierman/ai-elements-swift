import SwiftUI

/// Physical or logical transport used by a host-discovered audio input device.
public enum AIMicTransportKind: String, CaseIterable, Equatable, Hashable, Sendable {
    case builtIn
    case bluetooth
    case usb
    case continuity
    case aggregate
    case unknown

    public var label: String {
        switch self {
        case .builtIn: "Built-in"
        case .bluetooth: "Bluetooth"
        case .usb: "USB"
        case .continuity: "Continuity"
        case .aggregate: "Virtual"
        case .unknown: "External"
        }
    }

    public var systemImage: String {
        switch self {
        case .builtIn: "mic"
        case .bluetooth: "airpodspro"
        case .usb: "cable.connector"
        case .continuity: "iphone"
        case .aggregate: "waveform.path.ecg"
        case .unknown: "mic.circle"
        }
    }
}

/// Host-reported microphone authorization state for `AIMicSelector`.
public enum AIMicPermissionState: String, CaseIterable, Equatable, Sendable {
    case granted
    case undetermined
    case denied
    case restricted

    public var isAuthorized: Bool { self == .granted }

    public var label: String {
        switch self {
        case .granted: "Microphone access enabled"
        case .undetermined: "Microphone permission needed"
        case .denied: "Microphone access denied"
        case .restricted: "Microphone access restricted"
        }
    }

    public var actionLabel: String? {
        switch self {
        case .granted, .restricted: nil
        case .undetermined: "Allow access"
        case .denied: "Open Settings"
        }
    }

    public var systemImage: String {
        switch self {
        case .granted: "checkmark.circle.fill"
        case .undetermined: "mic.badge.plus"
        case .denied, .restricted: "mic.slash.fill"
        }
    }
}

/// A host-supplied audio input device descriptor rendered by `AIMicSelector`.
public struct AIMicDevice: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let transport: AIMicTransportKind
    public let channelCount: Int?
    public let sampleRateHz: Int?
    public let isDefault: Bool
    public let isAvailable: Bool
    public let subtitle: String?

    public init(
        id: String,
        name: String,
        transport: AIMicTransportKind = .builtIn,
        channelCount: Int? = nil,
        sampleRateHz: Int? = nil,
        isDefault: Bool = false,
        isAvailable: Bool = true,
        subtitle: String? = nil
    ) {
        self.id = id
        self.name = name
        self.transport = transport
        self.channelCount = channelCount
        self.sampleRateHz = sampleRateHz
        self.isDefault = isDefault
        self.isAvailable = isAvailable
        self.subtitle = subtitle
    }

    /// Concise hardware metadata line such as `"USB · 48 kHz · 2ch"`.
    public var technicalSummary: String {
        var parts: [String] = [transport.label]
        if let sampleRateHz, sampleRateHz > 0 {
            if sampleRateHz % 1_000 == 0 {
                parts.append("\(sampleRateHz / 1_000) kHz")
            } else {
                let khz = Double(sampleRateHz) / 1_000.0
                parts.append("\(AINumberFormat.fixed(khz, decimals: 1)) kHz")
            }
        }
        if let channelCount, channelCount > 0 {
            parts.append(channelCount == 1 ? "Mono" : "\(channelCount)ch")
        }
        return parts.joined(separator: " · ")
    }
}

/// Coarse loudness zone used to tint live input level meters.
public enum AIMicPeakState: String, Equatable, Sendable {
    case silent
    case normal
    case hot
    case clipping

    public var label: String {
        switch self {
        case .silent: "Quiet"
        case .normal: "Good level"
        case .hot: "Loud"
        case .clipping: "Clipping"
        }
    }
}

/// A single lit or unlit bar in a segmented microphone level meter.
public struct AIMicLevelSegment: Identifiable, Equatable, Sendable {
    public let id: Int
    public let isActive: Bool
    public let peakState: AIMicPeakState

    public init(id: Int, isActive: Bool, peakState: AIMicPeakState) {
        self.id = id
        self.isActive = isActive
        self.peakState = peakState
    }
}

/// Pure, unit-testable dB-to-meter math for `AIMicSelector`.
public enum AIMicLevelMeter {
    /// Converts a decibel reading (typically in `floorDecibels...0`) to `0...1`.
    public static func normalizedLevel(
        fromDecibels decibels: Double,
        floorDecibels: Double = -60
    ) -> Double {
        guard decibels.isFinite, floorDecibels.isFinite, floorDecibels < 0 else {
            return 0
        }
        if decibels <= floorDecibels { return 0 }
        if decibels >= 0 { return 1 }
        return (decibels - floorDecibels) / (0 - floorDecibels)
    }

    /// Clamps any raw normalized input level cleanly into `0...1`.
    public static func clampedLevel(_ level: Double) -> Double {
        guard level.isFinite else { return 0 }
        return min(1, max(0, level))
    }

    /// Maps a normalized level (`0...1`) to a loudness zone.
    public static func peakState(forNormalizedLevel level: Double) -> AIMicPeakState {
        let clamped = clampedLevel(level)
        if clamped < 0.03 { return .silent }
        if clamped < 0.72 { return .normal }
        if clamped < 0.92 { return .hot }
        return .clipping
    }

    /// Builds `barCount` discrete VU meter segments for `level` (`0...1`).
    public static func segments(level: Double, barCount: Int = 12) -> [AIMicLevelSegment] {
        let count = max(1, barCount)
        let clamped = clampedLevel(level)
        let litCount = Int((clamped * Double(count)).rounded(.toNearestOrAwayFromZero))
        return (0..<count).map { index in
            let threshold = Double(index + 1) / Double(count)
            let zone: AIMicPeakState
            if threshold >= 0.92 {
                zone = .clipping
            } else if threshold >= 0.72 {
                zone = .hot
            } else {
                zone = .normal
            }
            return AIMicLevelSegment(
                id: index,
                isActive: index < litCount,
                peakState: zone
            )
        }
    }

    /// Formats a decibel value for compact telemetry display.
    public static func formattedDecibels(_ decibels: Double, floorDecibels: Double = -60) -> String {
        guard decibels.isFinite, decibels > floorDecibels else { return "-∞ dB" }
        let rounded = Int(min(0, decibels).rounded())
        return "\(rounded) dB"
    }
}

/// Pure device filtering and deterministic ordering for `AIMicSelector`.
public enum AIMicSelectorFilter {
    /// Filters and orders host-provided microphones with available devices first,
    /// followed by selected/default devices, then alphabetical name.
    public static func filter(
        _ devices: [AIMicDevice],
        query: String = "",
        selectedID: String? = nil,
        includeUnavailable: Bool = true
    ) -> [AIMicDevice] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = devices.filter { device in
            if !includeUnavailable && !device.isAvailable { return false }
            guard !trimmed.isEmpty else { return true }
            if device.name.lowercased().contains(trimmed) { return true }
            if device.transport.label.lowercased().contains(trimmed) { return true }
            if let subtitle = device.subtitle?.lowercased(), subtitle.contains(trimmed) { return true }
            return false
        }

        return filtered.sorted { lhs, rhs in
            if lhs.isAvailable != rhs.isAvailable { return lhs.isAvailable }
            let lhsSelected = lhs.id == selectedID
            let rhsSelected = rhs.id == selectedID
            if lhsSelected != rhsSelected { return lhsSelected }
            if lhs.isDefault != rhs.isDefault { return lhs.isDefault }
            let nameOrder = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if nameOrder != .orderedSame { return nameOrder == .orderedAscending }
            return lhs.id < rhs.id
        }
    }
}

/// Liquid Glass microphone selector with permission banner, transport icons,
/// live segmented input level meter, and 44 pt HIG touch targets.
///
/// The host discovers hardware devices, reads audio levels, and handles
/// permission prompts; `AIMicSelector` never accesses audio hardware directly.
public struct AIMicSelector: View {
    private let title: String
    private let devices: [AIMicDevice]
    private let selectedID: String?
    private let permission: AIMicPermissionState
    private let inputLevel: Double?
    private let inputDecibels: Double?
    private let isMuted: Bool
    private let onSelect: (AIMicDevice) -> Void
    private let onToggleMute: (() -> Void)?
    private let onRequestPermission: (() -> Void)?
    private let onRefresh: (() -> Void)?

    @State private var searchQuery = ""
    @State private var selectionTrigger = 0
    @State private var muteTrigger = 0
    @State private var refreshTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14

    public init(
        title: String = "Microphone",
        devices: [AIMicDevice],
        selectedID: String?,
        permission: AIMicPermissionState = .granted,
        inputLevel: Double? = nil,
        inputDecibels: Double? = nil,
        isMuted: Bool = false,
        onSelect: @escaping (AIMicDevice) -> Void,
        onToggleMute: (() -> Void)? = nil,
        onRequestPermission: (() -> Void)? = nil,
        onRefresh: (() -> Void)? = nil
    ) {
        self.title = title
        self.devices = devices
        self.selectedID = selectedID
        self.permission = permission
        self.inputLevel = inputLevel
        self.inputDecibels = inputDecibels
        self.isMuted = isMuted
        self.onSelect = onSelect
        self.onToggleMute = onToggleMute
        self.onRequestPermission = onRequestPermission
        self.onRefresh = onRefresh
    }

    private var filteredDevices: [AIMicDevice] {
        AIMicSelectorFilter.filter(devices, query: searchQuery, selectedID: selectedID)
    }

    private var resolvedLevel: Double? {
        if let inputLevel { return AIMicLevelMeter.clampedLevel(inputLevel) }
        if let inputDecibels { return AIMicLevelMeter.normalizedLevel(fromDecibels: inputDecibels) }
        return nil
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if !permission.isAuthorized {
                    Divider().overlay(theme.border)
                    permissionBanner
                }
                if let level = resolvedLevel, permission.isAuthorized {
                    Divider().overlay(theme.border)
                    levelMeterBar(level: isMuted ? 0 : level)
                }
                if devices.count >= 4 {
                    Divider().overlay(theme.border)
                    searchBar
                }
                Divider().overlay(theme.border)
                deviceList
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(theme.border, lineWidth: 1)
            )
        }
        .sensoryFeedback(.selection, trigger: selectionTrigger)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: muteTrigger)
        .sensoryFeedback(.selection, trigger: refreshTrigger)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: isMuted ? "mic.slash.fill" : "mic.fill")
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(isMuted ? .red : theme.accent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.footnote.weight(.semibold))
                Text("\(devices.filter { $0.isAvailable }.count) available")
                    .font(.caption2)
                    .foregroundStyle(theme.muted)
            }

            Spacer(minLength: 8)

            if let onToggleMute {
                Button {
                    muteTrigger += 1
                    onToggleMute()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isMuted ? "mic.slash" : "mic")
                            .font(.system(size: 12, weight: .medium))
                        Text(isMuted ? "Muted" : "Mute")
                            .font(.caption.weight(.medium))
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .foregroundStyle(isMuted ? .red : theme.muted)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isMuted ? "Unmute microphone" : "Mute microphone")
            }

            if let onRefresh {
                Button {
                    refreshTrigger += 1
                    onRefresh()
                } label: {
                    AIIcon(.rotateCcw, size: iconSize)
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Refresh audio devices")
            }
        }
        .padding(.horizontal, padding)
        .frame(minHeight: theme.minimumInteractiveSize)
    }

    private var permissionBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: permission.systemImage)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(permission == .undetermined ? .orange : .red)
                .accessibilityHidden(true)

            Text(permission.label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            if let actionLabel = permission.actionLabel, let onRequestPermission {
                Button(actionLabel, action: onRequestPermission)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accent)
                    .frame(minHeight: theme.minimumInteractiveSize)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, padding)
        .padding(.vertical, 6)
        .background(Color.orange.opacity(0.08))
    }

    private func levelMeterBar(level: Double) -> some View {
        let segments = AIMicLevelMeter.segments(level: level, barCount: 14)
        let peak = AIMicLevelMeter.peakState(forNormalizedLevel: level)
        return HStack(spacing: 10) {
            Text(isMuted ? "Muted" : "Input")
                .font(.caption2.weight(.medium))
                .foregroundStyle(theme.muted)
                .frame(width: 42, alignment: .leading)

            HStack(spacing: 3) {
                ForEach(segments) { segment in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(segmentColor(segment))
                        .frame(height: 8)
                }
            }
            .animation(reduceMotion ? nil : .linear(duration: 0.08), value: level)
            .accessibilityHidden(true)

            if let inputDecibels {
                Text(isMuted ? "-∞ dB" : AIMicLevelMeter.formattedDecibels(inputDecibels))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.muted)
                    .frame(minWidth: 44, alignment: .trailing)
            }
        }
        .padding(.horizontal, padding)
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Microphone input level")
        .accessibilityValue(isMuted ? "Muted" : peak.label)
    }

    private func segmentColor(_ segment: AIMicLevelSegment) -> Color {
        guard segment.isActive else { return theme.border.opacity(0.6) }
        switch segment.peakState {
        case .silent, .normal: return .green
        case .hot: return .orange
        case .clipping: return .red
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            AIIcon(.search, size: 13)
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)
            TextField("Filter microphones", text: $searchQuery)
                .aiPlainTextFieldStyle()
                .font(.footnote)
            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                } label: {
                    AIIcon(.x, size: 12)
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear filter")
            }
        }
        .padding(.horizontal, padding)
        .frame(minHeight: theme.minimumInteractiveSize)
    }

    private var deviceList: some View {
        Group {
            if filteredDevices.isEmpty {
                Text(devices.isEmpty ? "No microphones found" : "No matching microphones")
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 18)
            } else {
                LazyVStack(spacing: 4) {
                    ForEach(filteredDevices) { device in
                        deviceRow(device)
                    }
                }
                .padding(8)
            }
        }
    }

    private func deviceRow(_ device: AIMicDevice) -> some View {
        let isSelected = device.id == selectedID
        return Button {
            guard device.isAvailable else { return }
            selectionTrigger += 1
            onSelect(device)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: device.transport.systemImage)
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(isSelected ? theme.accent : theme.muted)
                    .frame(width: 22)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(device.name)
                            .font(.callout.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(device.isAvailable ? .primary : theme.muted)
                            .lineLimit(1)
                        if device.isDefault {
                            Text("Default")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(theme.accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.accent.opacity(0.14), in: Capsule())
                        }
                        if !device.isAvailable {
                            Text("Offline")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(theme.muted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.surface, in: Capsule())
                        }
                    }

                    Text(device.subtitle ?? device.technicalSummary)
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if isSelected {
                    AIIcon(.check, size: 13)
                        .foregroundStyle(theme.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: theme.minimumInteractiveSize)
            .background(
                isSelected ? theme.accent.opacity(0.12) : Color.clear,
                in: RoundedRectangle(cornerRadius: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? theme.accent.opacity(0.35) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!device.isAvailable)
        .accessibilityLabel("\(device.name), \(device.technicalSummary)")
        .accessibilityValue(isSelected ? "Selected" : (device.isAvailable ? "Available" : "Offline"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

#if DEBUG
#Preview("Microphone selector") {
    let devices = [
        AIMicDevice(id: "builtin", name: "MacBook Pro Microphone", transport: .builtIn, channelCount: 1, sampleRateHz: 48_000, isDefault: true),
        AIMicDevice(id: "shure", name: "Shure MV7+", transport: .usb, channelCount: 2, sampleRateHz: 48_000),
        AIMicDevice(id: "airpods", name: "AirPods Pro", transport: .bluetooth, channelCount: 1, sampleRateHz: 24_000),
        AIMicDevice(id: "iphone", name: "Andrew's iPhone", transport: .continuity, channelCount: 1, sampleRateHz: 48_000, isAvailable: false)
    ]
    return VStack(spacing: 16) {
        AIMicSelector(
            devices: devices,
            selectedID: "shure",
            inputDecibels: -16,
            onSelect: { _ in },
            onToggleMute: {},
            onRefresh: {}
        )
        AIMicSelector(
            devices: [],
            selectedID: nil,
            permission: .denied,
            onSelect: { _ in },
            onRequestPermission: {}
        )
    }
    .padding(24)
    .frame(width: 420)
}
#endif
