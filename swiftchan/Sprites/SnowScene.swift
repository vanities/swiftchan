//
//  SnowScene.swift
//  swiftchan
//
//  Created on 12/24/22.
//

import OSLog
import SpriteKit
import UIKit

/// Snowfall in depth layers: a far haze of small slow dots, a middle layer, and a few large
/// crystals close to the reader. Everything is drawn in code, so the scene needs no asset files.
final class SnowScene: SKScene {
    private static let log = Logger(subsystem: "vanities.swiftchan", category: "snow")

    private struct Layer {
        let name: String
        let texture: SKTexture
        /// Flakes on screen per 390 pt of width (one compact iPhone).
        let density: CGFloat
        let size: CGFloat
        let scaleRange: CGFloat
        let speed: CGFloat
        let speedRange: CGFloat
        let alpha: CGFloat
        let alphaRange: CGFloat
        let rotationSpeed: CGFloat
        /// Peak sideways speed a gust adds, in points per second.
        let gust: CGFloat
        /// How far each flake wanders left and right on its own.
        let sway: CGFloat
        let swayPeriod: TimeInterval
    }

    private static let layers: [Layer] = [
        Layer(name: "far", texture: SnowTextures.dot, density: 36, size: 5, scaleRange: 0.5,
              speed: 34, speedRange: 14, alpha: 0.6, alphaRange: 0.3, rotationSpeed: 0,
              gust: 7, sway: 5, swayPeriod: 4.6),
        Layer(name: "mid", texture: SnowTextures.dot, density: 19, size: 8.5, scaleRange: 0.5,
              speed: 60, speedRange: 22, alpha: 0.8, alphaRange: 0.2, rotationSpeed: 0,
              gust: 12, sway: 9, swayPeriod: 3.4),
        Layer(name: "small crystals", texture: SnowTextures.crystal, density: 6, size: 12, scaleRange: 0.4,
              speed: 74, speedRange: 22, alpha: 0.8, alphaRange: 0.2, rotationSpeed: -0.35,
              gust: 14, sway: 11, swayPeriod: 3.1),
        Layer(name: "near", texture: SnowTextures.crystal, density: 4, size: 20, scaleRange: 0.5,
              speed: 98, speedRange: 30, alpha: 0.9, alphaRange: 0.1, rotationSpeed: 0.5,
              gust: 18, sway: 14, swayPeriod: 2.8)
    ]

    /// Flakes start this far above the top edge, so none pops into view.
    private static let topMargin: CGFloat = 24
    /// Extra width on each side for flakes that a gust carries in from off screen. A flake keeps
    /// the sideways speed it was born into, up to about 8 pt/s for half a minute in the far layer.
    private static let sideMargin: CGFloat = 280
    private static let gustPeriod: TimeInterval = 11

    private var emitters: [SKEmitterNode] = []
    private var sizeAtLastPrefill: CGSize = .zero

    /// White flakes vanish on a light page, so a light page gets ice-blue ones.
    var isOnLightBackground = false {
        didSet {
            guard oldValue != isOnLightBackground else { return }
            emitters.forEach(applyColor)
            // A flake keeps the color it was born with, and the slow ones live for half a minute.
            layoutEmitters(prefill: true)
        }
    }

    /// Low Power Mode halves the flake count. `SnowfallView` also halves the frame rate.
    var isReduced = false {
        didSet {
            guard oldValue != isReduced else { return }
            layoutEmitters(prefill: false)
        }
    }

    override init() {
        super.init(size: .zero)
        scaleMode = .resizeFill
        backgroundColor = .clear
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("SnowScene is built in code")
    }

    override func didMove(to view: SKView) {
        guard emitters.isEmpty else { return }
        emitters = Self.layers.map { layer in
            let emitter = SKEmitterNode()
            emitter.name = layer.name
            emitter.particleTexture = layer.texture
            emitter.particleSize = CGSize(width: layer.size, height: layer.size)
            emitter.particleScale = 1
            emitter.particleScaleRange = layer.scaleRange
            emitter.particleAlpha = layer.alpha
            emitter.particleAlphaRange = layer.alphaRange
            emitter.particleBlendMode = .alpha
            emitter.particleColorBlendFactor = 1
            emitter.emissionAngle = -.pi / 2
            emitter.emissionAngleRange = 0.18
            emitter.particleSpeed = layer.speed
            emitter.particleSpeedRange = layer.speedRange
            emitter.particleRotationRange = layer.rotationSpeed == 0 ? 0 : 2 * .pi
            emitter.particleRotationSpeed = layer.rotationSpeed
            emitter.particleAction = Self.swayAction(distance: layer.sway, period: layer.swayPeriod)
            applyColor(to: emitter)
            addChild(emitter)
            return emitter
        }
        layoutEmitters(prefill: true)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        // A rotation or an unfolding Duo exposes a wide empty strip, which would take half a
        // minute to fill from the top. A small resize keeps the flakes it has. The comparison is
        // with the last filled size, so a window dragged wider in small steps still refills.
        let filled = sizeAtLastPrefill
        let jumped = abs(size.width - filled.width) > filled.width / 4
            || abs(size.height - filled.height) > filled.height / 4
        layoutEmitters(prefill: filled == .zero || jumped)
    }

    override func update(_ currentTime: TimeInterval) {
        // The gust is an acceleration that averages zero, so the snow leans one way, then the
        // other, and never builds up a permanent sideways drift.
        let phase = currentTime * 2 * .pi / Self.gustPeriod
        let omega = 2 * CGFloat.pi / CGFloat(Self.gustPeriod)
        for (emitter, layer) in zip(emitters, Self.layers) {
            emitter.xAcceleration = layer.gust * omega * CGFloat(cos(phase) + 0.5 * cos(phase * 2.7 + 1.3))
        }
    }

    private func layoutEmitters(prefill: Bool) {
        guard !emitters.isEmpty, size.width > 0, size.height > 0 else { return }
        if prefill { sizeAtLastPrefill = size }
        let spawnWidth = size.width + 2 * Self.sideMargin
        var flakeCount: CGFloat = 0
        for (emitter, layer) in zip(emitters, Self.layers) {
            let slowest = layer.speed - layer.speedRange / 2
            let lifetime = (size.height + 2 * Self.topMargin + layer.size) / slowest
            let density = isReduced ? layer.density / 2 : layer.density
            emitter.position = CGPoint(x: size.width / 2, y: size.height + Self.topMargin)
            emitter.particlePositionRange = CGVector(dx: spawnWidth, dy: 0)
            emitter.particleLifetime = lifetime
            emitter.particleBirthRate = density * spawnWidth / 390 / lifetime
            flakeCount += density * size.width / 390
            if prefill {
                // Without this the first screen is empty and the snow walks in from the top.
                // The gust is zeroed first: held constant for a whole lifetime it would push
                // every older flake off the side. `update` restores it on the next frame.
                emitter.xAcceleration = 0
                emitter.resetSimulation()
                emitter.advanceSimulationTime(lifetime)
            }
        }
        Self.log.debug("[snow] layout width=\(Int(self.size.width)) height=\(Int(self.size.height)) onScreen=\(Int(flakeCount)) reduced=\(self.isReduced) prefill=\(prefill)")
    }

    private func applyColor(to emitter: SKEmitterNode) {
        emitter.particleColor = isOnLightBackground
            ? UIColor(red: 0.55, green: 0.68, blue: 0.86, alpha: 1)
            : .white
    }

    private static func swayAction(distance: CGFloat, period: TimeInterval) -> SKAction {
        let right = SKAction.moveBy(x: distance, y: 0, duration: period / 2)
        right.timingMode = .easeInEaseOut
        let left = SKAction.moveBy(x: -distance, y: 0, duration: period / 2)
        left.timingMode = .easeInEaseOut
        return .repeatForever(.sequence([right, left]))
    }
}

/// White flake shapes, tinted by the emitter. Drawn once and shared by every snow scene.
@MainActor
private enum SnowTextures {
    static let dot = SKTexture(image: drawDot(diameter: 24))
    static let crystal = SKTexture(image: drawCrystal(diameter: 64))

    private static func drawDot(diameter: CGFloat) -> UIImage {
        let size = CGSize(width: diameter, height: diameter)
        return UIGraphicsImageRenderer(size: size).image { context in
            let colors = [UIColor.white.cgColor, UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors as CFArray,
                                            locations: [0, 0.55, 1]) else { return }
            let center = CGPoint(x: diameter / 2, y: diameter / 2)
            context.cgContext.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                                 endCenter: center, endRadius: diameter / 2, options: [])
        }
    }

    private static func drawCrystal(diameter: CGFloat) -> UIImage {
        let size = CGSize(width: diameter, height: diameter)
        return UIGraphicsImageRenderer(size: size).image { context in
            let cg = context.cgContext
            let armLength = diameter * 0.44
            cg.translateBy(x: diameter / 2, y: diameter / 2)
            cg.setStrokeColor(UIColor.white.cgColor)
            cg.setLineCap(.round)
            cg.setLineWidth(diameter * 0.07)
            for _ in 0..<6 {
                cg.move(to: .zero)
                cg.addLine(to: CGPoint(x: 0, y: armLength))
                for (start, length) in [(0.45, 0.24), (0.72, 0.15)] {
                    let base = CGPoint(x: 0, y: armLength * start)
                    let reach = armLength * length
                    for side in [-1.0, 1.0] {
                        cg.move(to: base)
                        cg.addLine(to: CGPoint(x: side * reach * sin(.pi / 3), y: base.y + reach * cos(.pi / 3)))
                    }
                }
                cg.strokePath()
                cg.rotate(by: .pi / 3)
            }
        }
    }
}
