import Foundation
import SwiftUI

/// IceBrief 品牌灵魂组件：「活体冰核 · Living Ice Core」
/// - 程序化矢量光学冰块：顶面高透白冰 + 左侧冰川青折射 + 右侧晶蓝切面 + 内部悬浮热核 + 镜面高光扫掠
/// - 真实数据驱动物态：
///   1. 温度（-50° ～ +50°）驱动冰核次表面光色与折射通透度
///   2. 冰层厚度（0–100）驱动冰块内部稳态折射深度
///   3. 冰裂背离（crackCount > 0 或 crackIndex ≥ 18°）自动在晶体内部蚀刻锐利折射裂隙光脉
/// - 全程纯 Canvas 矢量绘制、零位图内存、120fps 锁帧，并自动尊重 Reduce Motion
public struct LivingIceCoreView: View {
    public let temperature: Double
    public var iceDepth: Int = 72
    public var crackCount: Int = 0
    public var crackIndex: Double = 0
    public var size: CGFloat = 104
    public var animated: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        temperature: Double,
        iceDepth: Int = 72,
        crackCount: Int = 0,
        crackIndex: Double = 0,
        size: CGFloat = 104,
        animated: Bool = true
    ) {
        self.temperature = temperature
        self.iceDepth = iceDepth
        self.crackCount = crackCount
        self.crackIndex = crackIndex
        self.size = size
        self.animated = animated
    }

    private var hasCracks: Bool {
        crackCount > 0 || crackIndex >= IceIndexCalculator.crackThreshold
    }

    private var coreColor: Color {
        IcePalette.thermalColor(for: temperature)
    }

    private var depthFactor: Double {
        min(max(Double(iceDepth) / 100.0, 0.25), 1.0)
    }

    private static var isAmbientMotionSuppressed: Bool {
        ProcessInfo.processInfo.arguments.contains("-icebrief-static-motion")
    }

    public var body: some View {
        let shouldAnimate = animated && !reduceMotion && !Self.isAmbientMotionSuppressed
        if shouldAnimate {
            PhaseAnimator([false, true]) { lifted in
                ZStack {
                    iceCanvas
                    specularSheenOverlay(swept: lifted)
                }
                .scaleEffect(lifted ? 1.018 : 1.0)
                .offset(y: lifted ? -2.4 : 0)
            } animation: { _ in
                .easeInOut(duration: 3.2)
            }
            .frame(width: size, height: size)
        } else {
            iceCanvas
                .frame(width: size, height: size)
        }
    }

    private func specularSheenOverlay(swept: Bool) -> some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.0),
                .init(color: Color.white.opacity(0.46), location: 0.48),
                .init(color: Color.white.opacity(0.14), location: 0.62),
                .init(color: .clear, location: 1.0),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .frame(width: size * 0.48, height: size * 1.15)
        .rotationEffect(.degrees(26))
        .offset(x: swept ? size * 0.42 : -size * 0.44, y: swept ? size * 0.08 : -size * 0.08)
        .opacity(swept ? 0.55 : 0.15)
        .mask {
            IsometricCubeMaskShape()
                .frame(width: size, height: size)
        }
        .allowsHitTesting(false)
    }

    private var iceCanvas: some View {
        Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: false) { ctx, sz in
            let cx = sz.width * 0.5
            let cy = sz.height * 0.505
            let r = min(sz.width, sz.height) * 0.415
            let dx = r * 0.866
            let dy = r * 0.50

            let top = CGPoint(x: cx, y: cy - r)
            let rightTop = CGPoint(x: cx + dx, y: cy - dy)
            let rightBot = CGPoint(x: cx + dx, y: cy + dy)
            let bottom = CGPoint(x: cx, y: cy + r)
            let leftBot = CGPoint(x: cx - dx, y: cy + dy)
            let leftTop = CGPoint(x: cx - dx, y: cy - dy)
            let center = CGPoint(x: cx, y: cy + r * 0.02)

            // 1. 冰块底部柔和焦散投影（光学接触影，赋予漂浮实感）
            let shadowRect = CGRect(
                x: cx - dx * 0.72,
                y: bottom.y - r * 0.14,
                width: dx * 1.44,
                height: r * 0.28
            )
            ctx.fill(
                Path(ellipseIn: shadowRect),
                with: .radialGradient(
                    Gradient(colors: [coreColor.opacity(0.20), coreColor.opacity(0.0)]),
                    center: CGPoint(x: cx, y: bottom.y),
                    startRadius: 2,
                    endRadius: dx * 0.75
                )
            )

            // 2. 外壳柔和倒角轮廓（6 边形等轴水晶）
            let outerHex = beveledPolygonPath(
                points: [top, rightTop, rightBot, bottom, leftBot, leftTop],
                cornerRatio: 0.14
            )
            ctx.fill(outerHex, with: .color(Color.white.opacity(0.85)))

            // 3. 顶面（高透白冰 + 光学冷青色散）
            var topFace = Path()
            topFace.move(to: top)
            topFace.addLine(to: rightTop)
            topFace.addLine(to: center)
            topFace.addLine(to: leftTop)
            topFace.closeSubpath()

            ctx.fill(
                topFace,
                with: .linearGradient(
                    Gradient(colors: [
                        Color.white,
                        Color(red: 229 / 255, green: 245 / 255, blue: 255 / 255),
                        coreColor.opacity(0.16),
                    ]),
                    startPoint: top,
                    endPoint: center
                )
            )

            // 4. 左侧面（清透冰川折射面 + 斜向焦散光带）
            var leftFace = Path()
            leftFace.move(to: leftTop)
            leftFace.addLine(to: center)
            leftFace.addLine(to: bottom)
            leftFace.addLine(to: leftBot)
            leftFace.closeSubpath()

            ctx.fill(
                leftFace,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 196 / 255, green: 233 / 255, blue: 255 / 255).opacity(0.75 + 0.2 * depthFactor),
                        Color(red: 118 / 255, green: 201 / 255, blue: 248 / 255).opacity(0.72),
                        IcePalette.aqua.opacity(0.32),
                    ]),
                    startPoint: leftTop,
                    endPoint: bottom
                )
            )

            // 5. 右侧面（深邃晶体蓝切面 + 边缘反光）
            var rightFace = Path()
            rightFace.move(to: center)
            rightFace.addLine(to: rightTop)
            rightFace.addLine(to: rightBot)
            rightFace.addLine(to: bottom)
            rightFace.closeSubpath()

            ctx.fill(
                rightFace,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 122 / 255, green: 202 / 255, blue: 252 / 255),
                        Color(red: 28 / 255, green: 136 / 255, blue: 228 / 255),
                        Color(red: 16 / 255, green: 108 / 255, blue: 204 / 255).opacity(0.88),
                    ]),
                    startPoint: rightTop,
                    endPoint: bottom
                )
            )

            // 6. 内部悬浮温标冰核（次表面散射 Subsurface Glow，随温度变色）
            let ir = r * (0.44 + 0.08 * depthFactor)
            let idx = ir * 0.866
            let idy = ir * 0.50
            let coreCenter = CGPoint(x: cx, y: cy + r * 0.04)

            let haloRect = CGRect(
                x: coreCenter.x - ir * 1.15,
                y: coreCenter.y - ir * 1.15,
                width: ir * 2.3,
                height: ir * 2.3
            )
            ctx.fill(
                Path(ellipseIn: haloRect),
                with: .radialGradient(
                    Gradient(colors: [
                        coreColor.opacity(abs(temperature) >= 20 ? 0.54 : 0.34),
                        coreColor.opacity(0.0),
                    ]),
                    center: coreCenter,
                    startRadius: 1,
                    endRadius: ir * 1.15
                )
            )

            let innerHex = beveledPolygonPath(
                points: [
                    CGPoint(x: coreCenter.x, y: coreCenter.y - ir),
                    CGPoint(x: coreCenter.x + idx, y: coreCenter.y - idy),
                    CGPoint(x: coreCenter.x + idx, y: coreCenter.y + idy),
                    CGPoint(x: coreCenter.x, y: coreCenter.y + ir),
                    CGPoint(x: coreCenter.x - idx, y: coreCenter.y + idy),
                    CGPoint(x: coreCenter.x - idx, y: coreCenter.y - idy),
                ],
                cornerRatio: 0.18
            )
            ctx.fill(
                innerHex,
                with: .linearGradient(
                    Gradient(colors: [
                        Color.white.opacity(0.68),
                        coreColor.opacity(abs(temperature) >= 20 ? 0.44 : 0.24),
                    ]),
                    startPoint: CGPoint(x: coreCenter.x, y: coreCenter.y - ir),
                    endPoint: CGPoint(x: coreCenter.x, y: coreCenter.y + ir)
                )
            )
            ctx.stroke(innerHex, with: .color(Color.white.opacity(0.62)), lineWidth: max(0.7, sz.width * 0.011))

            // 7. 内部阶梯光带（致敬冰块简报 AppIcon 的悬浮玻璃阶梯意象）
            if sz.width >= 56 {
                let stepW = ir * 0.88
                let stepH = max(2.2, sz.height * 0.032)
                for i in 0..<3 {
                    let frac = CGFloat(i)
                    let rect = CGRect(
                        x: coreCenter.x - stepW * 0.52 + frac * stepW * 0.14,
                        y: coreCenter.y - stepH * 2.1 + frac * (stepH * 1.9),
                        width: stepW * (0.94 - frac * 0.22),
                        height: stepH
                    )
                    ctx.fill(
                        Path(roundedRect: rect, cornerRadius: stepH / 2),
                        with: .color(Color.white.opacity(0.78 - Double(i) * 0.14))
                    )
                }
            }

            // 8. 冰裂晶脉（当存在显著跨维度温差背离时，晶体蚀刻出锐利折射裂隙）
            if hasCracks {
                var crack = Path()
                crack.move(to: CGPoint(x: cx - dx * 0.56, y: cy - dy * 0.28))
                crack.addLine(to: CGPoint(x: cx - dx * 0.16, y: cy - dy * 0.04))
                crack.addLine(to: CGPoint(x: cx + dx * 0.08, y: cy + dy * 0.22))
                crack.addLine(to: CGPoint(x: cx + dx * 0.48, y: cy + dy * 0.06))

                var branch = Path()
                branch.move(to: CGPoint(x: cx - dx * 0.16, y: cy - dy * 0.04))
                branch.addLine(to: CGPoint(x: cx - dx * 0.28, y: cy + dy * 0.42))

                let crackColor = crackIndex >= 28 ? IcePalette.coral : IcePalette.amber
                ctx.stroke(crack, with: .color(crackColor.opacity(0.65)), lineWidth: max(1.6, sz.width * 0.022))
                ctx.stroke(crack, with: .color(Color.white.opacity(0.95)), lineWidth: max(0.75, sz.width * 0.010))
                ctx.stroke(branch, with: .color(crackColor.opacity(0.5)), lineWidth: max(1.1, sz.width * 0.014))
                ctx.stroke(branch, with: .color(Color.white.opacity(0.85)), lineWidth: max(0.55, sz.width * 0.007))
            }

            // 9. 顶部静态微镜面光斑（动态扫掠光带已交由纯 GPU specularSheenOverlay 驱动）
            var sheen = Path()
            sheen.move(to: CGPoint(x: top.x - dx * 0.32, y: top.y + dy * 0.34))
            sheen.addLine(to: CGPoint(x: top.x - dx * 0.02, y: top.y + dy * 0.14))
            sheen.addLine(to: CGPoint(x: center.x + dx * 0.12, y: center.y - dy * 0.08))
            sheen.addLine(to: CGPoint(x: center.x - dx * 0.18, y: center.y + dy * 0.10))
            sheen.closeSubpath()
            ctx.fill(sheen, with: .color(Color.white.opacity(0.24)))

            // 10. 锐利冰棱高光线（Y 型中脊 + 外部光学包边）
            var ridge = Path()
            ridge.move(to: leftTop)
            ridge.addLine(to: center)
            ridge.addLine(to: rightTop)
            ridge.move(to: center)
            ridge.addLine(to: bottom)
            ctx.stroke(
                ridge,
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(0.96), Color.white.opacity(0.55)]),
                    startPoint: leftTop,
                    endPoint: bottom
                ),
                style: StrokeStyle(lineWidth: max(1.0, sz.width * 0.020), lineCap: .round, lineJoin: .round)
            )

            ctx.stroke(
                outerHex,
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(0.95), IcePalette.sky.opacity(0.45)]),
                    startPoint: top,
                    endPoint: bottom
                ),
                lineWidth: max(0.85, sz.width * 0.012)
            )

            // 11. 顶部星芒折射高光点
            if sz.width >= 60 {
                let glint = CGPoint(x: top.x - dx * 0.24, y: top.y + dy * 0.42)
                let gr = max(2.2, sz.width * 0.034)
                var star = Path()
                star.move(to: CGPoint(x: glint.x, y: glint.y - gr))
                star.addLine(to: CGPoint(x: glint.x, y: glint.y + gr))
                star.move(to: CGPoint(x: glint.x - gr, y: glint.y))
                star.addLine(to: CGPoint(x: glint.x + gr, y: glint.y))
                ctx.stroke(star, with: .color(Color.white.opacity(0.95)), lineWidth: max(1.0, sz.width * 0.014))
            }
        }
    }

    private func beveledPolygonPath(points: [CGPoint], cornerRatio: CGFloat) -> Path {
        guard points.count >= 3 else { return Path() }
        var path = Path()
        let n = points.count
        for i in 0..<n {
            let prev = points[(i - 1 + n) % n]
            let curr = points[i]
            let next = points[(i + 1) % n]

            let p1 = CGPoint(
                x: curr.x + (prev.x - curr.x) * cornerRatio,
                y: curr.y + (prev.y - curr.y) * cornerRatio
            )
            let p2 = CGPoint(
                x: curr.x + (next.x - curr.x) * cornerRatio,
                y: curr.y + (next.y - curr.y) * cornerRatio
            )

            if i == 0 {
                path.move(to: p1)
            } else {
                path.addLine(to: p1)
            }
            path.addQuadCurve(to: p2, control: curr)
        }
        path.closeSubpath()
        return path
    }
}

private struct IsometricCubeMaskShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY + rect.height * 0.005
        let r = min(rect.width, rect.height) * 0.415
        let dx = r * 0.866
        let dy = r * 0.50

        let pts = [
            CGPoint(x: cx, y: cy - r),
            CGPoint(x: cx + dx, y: cy - dy),
            CGPoint(x: cx + dx, y: cy + dy),
            CGPoint(x: cx, y: cy + r),
            CGPoint(x: cx - dx, y: cy + dy),
            CGPoint(x: cx - dx, y: cy - dy),
        ]
        var path = Path()
        for (idx, pt) in pts.enumerated() {
            if idx == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        return path
    }
}
