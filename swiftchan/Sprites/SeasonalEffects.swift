//
//  SeasonalEffects.swift
//  swiftchan
//

import SpriteKit
import SwiftUI

/// Decorations tied to the calendar: snow and Santa hats at Christmas, party hats on 4chan's
/// birthday. The reader can turn them off, so every one checks the setting as well as the date.
enum SeasonalEffects {
    static let settingKey = "seasonalEffects"
    static let enabledByDefault = true

    static func isChristmas(on date: Date, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.month, .day], from: date)
        return components.month == 12 && (24...26).contains(components.day ?? 0)
    }

    static func isFourchanBirthday(on date: Date, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.month, .day], from: date)
        return components.month == 10 && components.day == 1
    }

    static func showsSnow(enabled: Bool, isChristmas: Bool, reduceMotion: Bool) -> Bool {
        enabled && isChristmas && !reduceMotion
    }
}

extension View {
    /// Snow over this view at Christmas, unless the reader has turned Seasonal Effects off.
    func seasonalSnow() -> some View {
        modifier(SeasonalSnowModifier())
    }
}

private struct SeasonalSnowModifier: ViewModifier {
    @AppStorage(SeasonalEffects.settingKey) private var seasonalEffects = SeasonalEffects.enabledByDefault
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay {
            if SeasonalEffects.showsSnow(enabled: seasonalEffects,
                                         isChristmas: Date.isChristmas(),
                                         reduceMotion: reduceMotion) {
                SnowfallView()
            }
        }
    }
}

private struct SnowfallView: View {
    @AppStorage("chanTheme") private var theme = ChanTheme.system
    @Environment(\.colorScheme) private var colorScheme
    @State private var scene = SnowScene()
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    /// Themes other than System force a light page (see `ContentView`).
    private var isOnLightBackground: Bool {
        theme != .system || colorScheme == .light
    }

    var body: some View {
        SpriteView(scene: scene,
                   preferredFramesPerSecond: lowPower ? 30 : 60,
                   options: [.allowsTransparency, .ignoresSiblingOrder])
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                scene.isOnLightBackground = isOnLightBackground
                scene.isReduced = lowPower
            }
            .onChange(of: isOnLightBackground) { _, light in
                scene.isOnLightBackground = light
            }
            .onChange(of: lowPower) { _, reduced in
                scene.isReduced = reduced
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }
}
