# Multi-Platform Portability & Swift 6 Concurrency

Adopt `AIElementsSwift` safely across macOS, iOS, iPadOS, visionOS, tvOS, and watchOS under Swift 6 strict concurrency checking.

## Supported Apple Platforms

`Package.swift` declares native support for:

| Platform | Floor | Liquid Glass & Material Behavior |
| --- | --- | --- |
| macOS | 14.2+ | Native `.glassEffect` on macOS 26+, `.ultraThinMaterial` earlier, `.regularMaterial` under Reduce Transparency |
| iOS & iPadOS | 17.0+ | Native `.glassEffect` on iOS 26+, `.ultraThinMaterial` earlier, `.regularMaterial` under Reduce Transparency |
| visionOS | 1.0+ | Material fallbacks (`.ultraThinMaterial` / `.regularMaterial` under Reduce Transparency); `.glassEffect` is excluded at compile time |
| tvOS | 17.0+ | Native `.glassEffect` on tvOS 26+, material fallbacks earlier; popovers degrade to sheets, `AIThinkingSlider` uses accessible stepper buttons |
| watchOS | 10.0+ | Native `.glassEffect` on watchOS 26+, material fallbacks earlier; popovers degrade to sheets, pointer hover/key-press/tooltip modifiers are no-ops |

## Platform-Guarded Affordances

Components avoid compiling platform-restricted modifiers directly:

- **Clipboard (`AIPasteboard`)**: writes via `AppKit.NSPasteboard` on macOS and `UIKit.UIPasteboard` on iOS/iPadOS/visionOS. On tvOS and watchOS, ``AIPasteboard/copy(_:)`` is a safe no-op and `AIPasteboard.isSupported` returns `false`.
- **Popovers**: degrade automatically to `.sheet(isPresented:)` on tvOS and watchOS.
- **Text selection, tooltips, hover, and menu/text-field styles**: guarded behind compile-time `#if` checks so shared SwiftUI packages (such as `Hare` and `Abacus`) can link `AIElementsSwift` across every Apple target without conditional imports.

## Swift 6 Strict Concurrency Guarantees

- **Value types & themes**: ``AIElementsTheme``, ``AICodePalette``, ``AIDiffPalette``, and all public model/state descriptors conform to `Sendable`, eliminating non-`Sendable` `EnvironmentKey` warnings.
- **UI task lifecycle**: clipboard confirmation reset timers run inside `Task { @MainActor in ... }` and cancel cleanly in `.onDisappear`.
- **Zero idle timers**: live 1 Hz `TimelineView` clocks in ``AIToolCallTimeline``, ``AIStreamingIndicator``, and ``AISystemBanner`` mount only while an active running step or future countdown exists.
