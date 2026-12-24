import CoreMotion
import Metal
import os
import SceneKit
import simd
import SwiftUI
import UIKit

// MARK: - Continuous Thermal Optical Profile (-50° ... +50°)

public struct CrystalThermalProfile: Equatable, Sendable {
    public let temperature: Double
    public let band: IceThermalBand
    /// Subtle sRGB tint across crystal-clear flat glass panes (0...1)
    public let shellTint: SIMD3<Float>
    /// High-contrast sRGB jewel refraction tint along all 12 beveled cube edges (pops crisply on white!)
    public let rimTint: SIMD3<Float>
    /// Rich saturated sRGB nucleus color (0...1)
    public let coreColor: SIMD3<Float>
    /// Luminous sRGB nucleus inner glow (0...1)
    public let coreGlow: SIMD3<Float>
    /// Soft radial aura color for frameless Hero backdrop
    public let auraHex: Int
    /// Physical state strengths (0...1)
    public let frostStrength: Float
    public let dropletStrength: Float
    public let meltPoolStrength: Float
    public let steamStrength: Float
    public let bubbleSpeed: Float

    public static func forTemperature(_ raw: Double) -> CrystalThermalProfile {
        let t = min(max(raw.isFinite ? raw : 0.0, -50.0), 50.0)
        let band = IceThermalBand.from(temperature: t)

        struct Stop {
            let temp: Double
            let shell: SIMD3<Float>
            let rim: SIMD3<Float>
            let core: SIMD3<Float>
            let glow: SIMD3<Float>
        }

        let stops: [Stop] = [
            // -50° Deep Freeze: vivid sapphire-cobalt diamond crystal
            Stop(
                temp: -50,
                shell: SIMD3(0.72, 0.87, 1.00),
                rim: SIMD3(0.14, 0.44, 0.96),
                core: SIMD3(0.12, 0.40, 0.95),
                glow: SIMD3(0.48, 0.78, 1.00)
            ),
            // -22° Hard Frost: electric glacier azure
            Stop(
                temp: -22,
                shell: SIMD3(0.76, 0.91, 1.00),
                rim: SIMD3(0.10, 0.56, 0.96),
                core: SIMD3(0.10, 0.54, 0.96),
                glow: SIMD3(0.50, 0.84, 1.00)
            ),
            // -10° Light Chill: pure borosilicate sky-cerulean diamond
            Stop(
                temp: -10,
                shell: SIMD3(0.78, 0.94, 1.00),
                rim: SIMD3(0.10, 0.65, 0.96),
                core: SIMD3(0.12, 0.66, 0.97),
                glow: SIMD3(0.56, 0.91, 1.00)
            ),
            // 0° Ice Point: diamond emerald-aqua clarity
            Stop(
                temp: 0,
                shell: SIMD3(0.76, 0.97, 0.94),
                rim: SIMD3(0.05, 0.70, 0.66),
                core: SIMD3(0.06, 0.73, 0.68),
                glow: SIMD3(0.48, 0.95, 0.90)
            ),
            // +10° Early Thaw: sunlit honey-amber crystal
            Stop(
                temp: 10,
                shell: SIMD3(1.00, 0.93, 0.78),
                rim: SIMD3(0.94, 0.55, 0.08),
                core: SIMD3(0.98, 0.56, 0.10),
                glow: SIMD3(1.00, 0.84, 0.44)
            ),
            // +24° Warming: glowing sunset-coral quartz
            Stop(
                temp: 24,
                shell: SIMD3(1.00, 0.88, 0.80),
                rim: SIMD3(0.96, 0.36, 0.16),
                core: SIMD3(0.97, 0.38, 0.18),
                glow: SIMD3(1.00, 0.72, 0.48)
            ),
            // +50° Boiling: incandescent ruby-crimson crystal
            Stop(
                temp: 50,
                shell: SIMD3(1.00, 0.84, 0.84),
                rim: SIMD3(0.90, 0.18, 0.28),
                core: SIMD3(0.94, 0.20, 0.32),
                glow: SIMD3(1.00, 0.58, 0.58)
            ),
        ]

        var lo = stops[0]
        var hi = stops[stops.count - 1]
        for i in 0..<(stops.count - 1) {
            if t >= stops[i].temp && t <= stops[i + 1].temp {
                lo = stops[i]
                hi = stops[i + 1]
                break
            }
        }
        let span = max(0.001, hi.temp - lo.temp)
        let f = Float(min(max((t - lo.temp) / span, 0.0), 1.0))

        func lerp(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> {
            a + (b - a) * f
        }

        let frostStrength = Float(min(max((-t - 12.0) / 28.0, 0.0), 1.0))
        let dropletStrength = Float(min(max((t - 4.0) / 10.0, 0.0), 1.0))
        let meltPoolStrength = Float(min(max((t - 13.0) / 14.0, 0.0), 1.0))
        let steamStrength = Float(min(max((t - 26.0) / 14.0, 0.0), 1.0))
        let bubbleSpeed = Float(0.28 + min(max((t + 20.0) / 70.0, 0.0), 1.0) * 1.65)

        let auraHex: Int = {
            switch band {
            case .deepFreeze: return 0x2A66EE
            case .hardFrost: return 0x1690F0
            case .lightChill: return 0x2EB2FF
            case .icePoint: return 0x0CBEB0
            case .earlyThaw: return 0xFF9814
            case .warming: return 0xFF622E
            case .boiling: return 0xEE3C52
            }
        }()

        return CrystalThermalProfile(
            temperature: t,
            band: band,
            shellTint: lerp(lo.shell, hi.shell),
            rimTint: lerp(lo.rim, hi.rim),
            coreColor: lerp(lo.core, hi.core),
            coreGlow: lerp(lo.glow, hi.glow),
            auraHex: auraHex,
            frostStrength: frostStrength,
            dropletStrength: dropletStrength,
            meltPoolStrength: meltPoolStrength,
            steamStrength: steamStrength,
            bubbleSpeed: bubbleSpeed
        )
    }
}

// MARK: - Shared 60Hz CoreMotion Gyroscope Provider (Thread-Safe for SceneKit Render Thread)

final class CrystalGyroProvider: @unchecked Sendable {
    static let shared = CrystalGyroProvider()

    private let manager = CMMotionManager()
    private let lock = OSAllocatedUnfairLock(initialState: SIMD2<Float>(0, 0))
    private let refLock = NSLock()
    private var refCount = 0

    var tilt: SIMD2<Float> {
        lock.withLock { $0 }
    }

    private init() {}

    func acquire() {
        refLock.lock()
        refCount += 1
        let shouldStart = (refCount == 1)
        refLock.unlock()
        guard shouldStart else { return }
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        let queue = OperationQueue()
        queue.name = "com.wenjinliu.icebrief.crystal-gyro"
        queue.maxConcurrentOperationCount = 1
        manager.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let rawX = Float(min(max(motion.gravity.x * 1.55, -1.0), 1.0))
            let rawY = Float(min(max((motion.gravity.y + 0.62) * 1.75, -1.0), 1.0))
            let alpha: Float = 0.16
            self.lock.withLock { state in
                state = SIMD2(
                    state.x + (rawX - state.x) * alpha,
                    state.y + (rawY - state.y) * alpha
                )
            }
        }
    }

    func release() {
        refLock.lock()
        refCount = max(0, refCount - 1)
        let shouldStop = (refCount == 0)
        refLock.unlock()
        if shouldStop, manager.isDeviceMotionActive {
            manager.stopDeviceMotionUpdates()
        }
    }
}

// MARK: - Procedural Cut-Crystal Meshes & Exact sRGB-Premultiplied Metal Fragment Shaders

private enum CrystalAssets {
    /// Minimal 2×2 white texture so SceneKit guarantees `_surface.diffuseTexcoord` is bound in `.fragment` shaders.
    static let white2x2Image: UIImage = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
    }()

    /// Procedurally sculpted artisan cut-crystal superellipsoid cube with analytical 12-edge/8-corner bevel mask baked into UV.x.
    /// - `uv.x`: `0.0` on flat glass faces, `1.0` sharply along all 12 chamfered cube edges & 8 diamond corners
    /// - `uv.y`: `1.0` on top face, `0.5` on side faces, `0.0` on bottom face
    static func makeSuperellipsoidGeometry(
        radius: Float,
        exponent: Float,
        uSegments: Int = 56,
        vSegments: Int = 40,
        organicRipple: Float = 0.0
    ) -> SCNGeometry {
        func spow(_ val: Float, _ e: Float) -> Float {
            let s: Float = val < 0 ? -1 : 1
            return s * pow(max(abs(val), 1e-6), e)
        }

        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        vertices.reserveCapacity((uSegments + 1) * (vSegments + 1))
        normals.reserveCapacity((uSegments + 1) * (vSegments + 1))
        uvs.reserveCapacity((uSegments + 1) * (vSegments + 1))

        let normExp = max(0.22, 2.0 - exponent)

        for iv in 0...vSegments {
            let vf = Float(iv) / Float(vSegments)
            let phi = (-Float.pi * 0.496) + vf * (Float.pi * 0.992)
            let cPhi = cos(phi)
            let sPhi = sin(phi)

            for iu in 0...uSegments {
                let uf = Float(iu) / Float(uSegments)
                let theta = uf * Float.pi * 2.0
                let cTh = cos(theta)
                let sTh = sin(theta)

                var px = radius * spow(cPhi, exponent) * spow(cTh, exponent)
                var py = radius * spow(sPhi, exponent)
                var pz = radius * spow(cPhi, exponent) * spow(sTh, exponent)

                if organicRipple > 0 {
                    let wave = 1.0 + organicRipple * (
                        sin(px * 4.2 + py * 3.1) * cos(pz * 3.8)
                        + 0.45 * cos(py * 5.6 - px * 2.4)
                    )
                    px *= wave
                    py *= wave
                    pz *= wave
                }

                var nx = spow(cPhi, normExp) * spow(cTh, normExp)
                var ny = spow(sPhi, normExp)
                var nz = spow(cPhi, normExp) * spow(sTh, normExp)
                let len = max(1e-5, sqrt(nx * nx + ny * ny + nz * nz))
                nx /= len
                ny /= len
                nz /= len

                // Exact analytical 12-edge & 8-corner chamfer detector in object space:
                // 0.0 on the 6 flat cube faces, 0.5 along the 12 edges, 1.0 at the 8 corners!
                let edgeMix = abs(nx * ny) + abs(ny * nz) + abs(nz * nx)
                let bevelU = min(max(edgeMix * 2.25, 0.0), 1.0)
                let topV = min(max(ny * 0.5 + 0.5, 0.0), 1.0)

                vertices.append(SCNVector3(px, py, pz))
                normals.append(SCNVector3(nx, ny, nz))
                uvs.append(CGPoint(x: CGFloat(bevelU), y: CGFloat(topV)))
            }
        }

        var indices: [UInt32] = []
        indices.reserveCapacity(uSegments * vSegments * 6)
        let stride = uSegments + 1
        for iv in 0..<vSegments {
            for iu in 0..<uSegments {
                let a = UInt32(iv * stride + iu)
                let b = UInt32(iv * stride + iu + 1)
                let c = UInt32((iv + 1) * stride + iu)
                let d = UInt32((iv + 1) * stride + iu + 1)
                indices.append(a)
                indices.append(b)
                indices.append(d)
                indices.append(a)
                indices.append(d)
                indices.append(c)
            }
        }

        let vSrc = SCNGeometrySource(vertices: vertices)
        let nSrc = SCNGeometrySource(normals: normals)
        let uvSrc = SCNGeometrySource(textureCoordinates: uvs)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: [vSrc, nSrc, uvSrc], elements: [element])
    }

    static func makeFrostShard(height: Float, radius: Float) -> SCNGeometry {
        let pyramid = SCNCone(topRadius: 0.0, bottomRadius: CGFloat(radius), height: CGFloat(height))
        pyramid.radialSegmentCount = 6
        return pyramid
    }

    static func makeVaporRibbon(height: Float, sway: Float, phase: Float) -> SCNGeometry {
        let segs = 24
        let widthBase: Float = 0.086
        var verts: [SCNVector3] = []
        var norms: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var indices: [UInt32] = []

        for i in 0...segs {
            let t = Float(i) / Float(segs)
            let y = t * height
            let taper = sin(t * Float.pi)
            let w = widthBase * (0.20 + 0.80 * taper)
            let cx = sin(t * 4.6 + phase) * sway * (0.22 + 0.78 * t)
            let cz = cos(t * 3.8 + phase) * sway * 0.55 * (0.22 + 0.78 * t)
            let angle = t * 2.0 + phase
            let dx = cos(angle) * w
            let dz = sin(angle) * w

            verts.append(SCNVector3(cx - dx, y, cz - dz))
            verts.append(SCNVector3(cx + dx, y, cz + dz))
            let n = SCNVector3(-sin(angle), 0.18, cos(angle))
            norms.append(n)
            norms.append(n)
            uvs.append(CGPoint(x: 0.0, y: CGFloat(t)))
            uvs.append(CGPoint(x: 1.0, y: CGFloat(t)))
        }

        for i in 0..<segs {
            let base = UInt32(i * 2)
            indices.append(contentsOf: [base, base + 1, base + 3, base, base + 3, base + 2])
        }

        let vSrc = SCNGeometrySource(vertices: verts)
        let nSrc = SCNGeometrySource(normals: norms)
        let uvSrc = SCNGeometrySource(textureCoordinates: uvs)
        let elem = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: [vSrc, nSrc, uvSrc], elements: [elem])
    }

    /// Crisp artisan-cut borosilicate cube (`exponent = 0.25` gives planar optical windows + sharp diamond bevels).
    static let outerShellGeometry: SCNGeometry = makeSuperellipsoidGeometry(
        radius: 0.96,
        exponent: 0.25,
        uSegments: 56,
        vSegments: 40,
        organicRipple: 0.004
    )

    static let innerCoreGeometry: SCNGeometry = makeSuperellipsoidGeometry(
        radius: 0.55,
        exponent: 0.42,
        uSegments: 40,
        vSegments: 28,
        organicRipple: 0.012
    )

    /// Direct `.fragment` shader for INNER BACK-FACE glass walls.
    /// Uses inverse-gamma premultiplication `pow(col * alpha, 2.2)` so transparent `BGRA8Unorm_sRGB` `CAMetalLayer`
    /// composites with ZERO milky white halo over light backgrounds — showing crisp internal back-wall bevel refraction!
    static let outerBackFragmentShader: String = """
    #pragma arguments
    float3 u_tintColor;
    float3 u_rimColor;
    float2 u_gyroShift;
    #pragma body
    float bevel = _surface.diffuseTexcoord.x;
    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float ndotv = abs(dot(n, v));
    float fresnel = pow(1.0 - ndotv, 2.8);
    float backEdge = smoothstep(0.24, 0.88, bevel);

    float3 col = mix(u_tintColor, u_rimColor * 0.92, 0.45 + backEdge * 0.50);
    float alpha = clamp(0.02 + backEdge * 0.26 + fresnel * 0.16, 0.015, 0.42);
    float3 premul = clamp(col * alpha, 0.0001, 1.0);
    _output.color = float4(pow(premul, float3(2.2)), alpha);
    """

    /// Direct `.fragment` shader for OUTER FRONT-FACE diamond borosilicate optical glass:
    /// - Flat cube faces stay crystal-clear (`alpha ~ 0.04`) with a live gyro-reactive studio reflection streak
    /// - All 12 chamfered cube edges & 8 corners glow with razor-sharp chromatic glass refraction + prismatic dispersion + white diamond highlights!
    static let outerFrontFragmentShader: String = """
    #pragma arguments
    float3 u_tintColor;
    float3 u_rimColor;
    float2 u_gyroShift;
    float u_frost;
    #pragma body
    float bevel = _surface.diffuseTexcoord.x;
    float topCatch = _surface.diffuseTexcoord.y;

    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float ndotv = clamp(dot(n, v), 0.0, 1.0);
    float fresnel = pow(1.0 - ndotv, 2.4);
    float silhouette = pow(1.0 - ndotv, 4.4);

    // Analytical 12-edge & 8-corner bevel bands
    float edgeBand = smoothstep(0.16, 0.78, bevel);
    float edgeCrest = pow(smoothstep(0.34, 0.96, bevel), 1.45);
    float flatMask = 1.0 - edgeBand;

    // Three studio softbox lights driven LIVE by iPhone gyroscope tilt
    float3 l1 = normalize(float3(0.46 + u_gyroShift.x * 0.78, 0.78 + u_gyroShift.y * 0.62, 0.44));
    float spec1 = pow(clamp(dot(n, normalize(l1 + v)), 0.0, 1.0), 72.0);
    float faceSheen = pow(clamp(dot(n, normalize(l1 + v)), 0.0, 1.0), 16.0) * flatMask;

    float3 l2 = normalize(float3(-0.72 - u_gyroShift.x * 0.56, 0.26 + u_gyroShift.y * 0.46, 0.64));
    float spec2 = pow(clamp(dot(n, normalize(l2 + v)), 0.0, 1.0), 42.0);

    float3 l3 = normalize(float3(0.20 - u_gyroShift.y * 0.42, -0.78, 0.58));
    float spec3 = pow(clamp(dot(n, normalize(l3 + v)), 0.0, 1.0), 28.0);

    // Live gyro-reactive prismatic rainbow dispersion concentrated on beveled crystal edges
    float phase = n.x * 3.4 + n.y * 2.5 + u_gyroShift.x * 3.0 + u_gyroShift.y * 2.2;
    float3 prism = float3(
        0.55 + 0.45 * sin(phase),
        0.65 + 0.35 * sin(phase + 2.094),
        0.82 + 0.18 * sin(phase + 4.188)
    );

    // Delicate top-face sky luminance vs clear tinted side planes
    float3 faceCol = mix(u_tintColor, float3(1.0, 1.0, 1.0), topCatch * 0.35);
    // Rich high-contrast borosilicate edge refraction so the cube silhouette is unmistakable on pure white
    float3 bevelCol = mix(u_rimColor * 0.88, prism, 0.26 * edgeCrest);
    float3 col = mix(faceCol, bevelCol, clamp(edgeBand * 0.92 + fresnel * 0.55, 0.0, 1.0));

    // Crisp pure-white diamond specular glints along edges + studio window reflection
    float whiteGlint = clamp(spec1 * 1.15 + spec2 * 0.68 + spec3 * 0.36 + faceSheen * 0.55 + edgeCrest * topCatch * 0.42, 0.0, 0.96);
    col = mix(col, float3(1.0, 1.0, 1.0), whiteGlint);
    col = mix(col, float3(0.84, 0.94, 1.0), u_frost * (0.14 + edgeBand * 0.26));

    // Flat faces: ultra-clear diamond glass (alpha ~ 0.045)
    // 12 edges & 8 corners: crisp optical refraction & studio specular (alpha ~ 0.48..0.92)
    float alpha = clamp(
        0.042
        + edgeBand * 0.44
        + edgeCrest * 0.22
        + fresnel * 0.26
        + silhouette * 0.28
        + faceSheen * 0.26
        + spec1 * 0.88
        + spec2 * 0.45
        + u_frost * (0.06 + edgeBand * 0.18),
        0.04,
        0.95
    );
    float3 premul = clamp(col * alpha, 0.0001, 1.0);
    _output.color = float4(pow(premul, float3(2.2)), alpha);
    """

    /// Direct `.fragment` shader for the suspended luminous inner crystal nucleus (deep vibrant jewel core!).
    static let innerCoreFragmentShader: String = """
    #pragma arguments
    float3 u_coreColor;
    float3 u_coreGlow;
    float2 u_gyroShift;
    #pragma body
    float bevel = _surface.diffuseTexcoord.x;
    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float ndotv = clamp(dot(n, v), 0.0, 1.0);
    float rim = pow(1.0 - ndotv, 1.85);

    float3 keyL = normalize(float3(0.45 + u_gyroShift.x * 0.55, 0.74 + u_gyroShift.y * 0.45, 0.52));
    float diff = clamp(dot(n, keyL) * 0.5 + 0.5, 0.0, 1.0);
    float spec = pow(clamp(dot(n, normalize(keyL + v)), 0.0, 1.0), 38.0);

    // Rich translucent gemstone interior: bright glowing core heart, deeply saturated faceted rim + liquid-glass sheen
    float3 base = mix(u_coreColor * 0.84, u_coreGlow, pow(ndotv, 1.15) * 0.66 + diff * 0.30);
    base = mix(base, u_coreColor * 0.64, clamp(rim * 0.52 + bevel * 0.22, 0.0, 0.74));
    float3 col = mix(base, float3(1.0, 1.0, 1.0), clamp(spec * 0.84 + pow(ndotv, 3.0) * 0.22, 0.0, 0.92));
    float alpha = clamp(0.78 + rim * 0.16, 0.76, 0.94);
    float3 premul = clamp(col * alpha, 0.0001, 1.0);
    _output.color = float4(pow(premul, float3(2.2)), alpha);
    """

    /// Direct `.fragment` shader for glistening internal 3D air bubbles.
    static let bubbleFragmentShader: String = """
    #pragma arguments
    float3 u_rimColor;
    float2 u_gyroShift;
    #pragma body
    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float ndotv = clamp(dot(n, v), 0.0, 1.0);
    float rim = pow(1.0 - ndotv, 1.6);
    float3 l = normalize(float3(0.45 + u_gyroShift.x * 0.5, 0.76 + u_gyroShift.y * 0.4, 0.52));
    float spec = pow(clamp(dot(n, normalize(l + v)), 0.0, 1.0), 36.0);
    float3 col = mix(u_rimColor * 0.85, float3(1.0, 1.0, 1.0), clamp(0.50 + spec * 0.90 + rim * 0.40, 0.0, 1.0));
    float alpha = clamp(0.32 + rim * 0.52 + spec * 0.65, 0.28, 0.95);
    float3 premul = clamp(col * alpha, 0.0001, 1.0);
    _output.color = float4(pow(premul, float3(2.2)), alpha);
    """

    /// High-contrast glistening water-droplet shader for Early Thaw / Warming outer condensation beads.
    static let dropletFragmentShader: String = """
    #pragma arguments
    float3 u_rimColor;
    float2 u_gyroShift;
    #pragma body
    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float ndotv = clamp(dot(n, v), 0.0, 1.0);
    float rim = pow(1.0 - ndotv, 1.5);
    float3 l = normalize(float3(0.42 + u_gyroShift.x * 0.5, 0.78 + u_gyroShift.y * 0.4, 0.52));
    float spec = pow(clamp(dot(n, normalize(l + v)), 0.0, 1.0), 48.0);
    float3 bodyCol = mix(float3(0.98, 0.96, 0.92), u_rimColor * 0.74, clamp(rim * 1.15, 0.0, 1.0));
    float3 col = mix(bodyCol, float3(1.0, 1.0, 1.0), clamp(spec * 1.1, 0.0, 0.98));
    float alpha = clamp(0.28 + rim * 0.68 + spec * 0.72, 0.26, 0.96);
    float3 premul = clamp(col * alpha, 0.0001, 1.0);
    _output.color = float4(pow(premul, float3(2.2)), alpha);
    """

    /// Direct `.fragment` shader for faceted frost shards, melt pool & blown-glass ascending vapor ribbons.
    static let accentCrystalFragmentShader: String = """
    #pragma arguments
    float3 u_coreColor;
    float3 u_coreGlow;
    float u_alphaScale;
    #pragma body
    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float ndotv = abs(dot(n, v));
    float rim = pow(1.0 - ndotv, 1.7);
    float3 l = normalize(float3(0.42, 0.76, 0.54));
    float spec = pow(clamp(abs(dot(n, normalize(l + v))), 0.0, 1.0), 26.0);
    float3 col = mix(u_coreColor * 0.85, u_coreGlow, 0.38 + (1.0 - rim) * 0.25);
    col = mix(col, float3(1.0, 1.0, 1.0), clamp(spec * 0.65 + rim * 0.28, 0.0, 0.90));
    float alpha = clamp((0.52 + rim * 0.42 + spec * 0.28) * u_alphaScale, 0.0, 0.94);
    float3 premul = clamp(col * alpha, 0.0001, 1.0);
    _output.color = float4(pow(premul, float3(2.2)), alpha);
    """

    /// Soft radial colored caustic image for the floating ground reflection disc.
    static func makeCausticImage(color: SIMD3<Float>, strength: Float = 0.24) -> UIImage {
        let size = 128
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format).image { ctx in
            let cg = ctx.cgContext
            let cs = CGColorSpaceCreateDeviceRGB()
            let c0 = UIColor(red: CGFloat(color.x), green: CGFloat(color.y), blue: CGFloat(color.z), alpha: CGFloat(strength)).cgColor
            let c1 = UIColor(red: CGFloat(color.x), green: CGFloat(color.y), blue: CGFloat(color.z), alpha: CGFloat(strength * 0.35)).cgColor
            let c2 = UIColor(red: CGFloat(color.x), green: CGFloat(color.y), blue: CGFloat(color.z), alpha: 0.0).cgColor
            if let grad = CGGradient(colorsSpace: cs, colors: [c0, c1, c2] as CFArray, locations: [0.0, 0.45, 1.0]) {
                let center = CGPoint(x: size / 2, y: size / 2)
                cg.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: CGFloat(size / 2), options: [])
            }
        }
    }
}

// MARK: - Complete Real-Time 3D Crystal Scene Controller

final class CrystalIceSceneController: NSObject, SCNSceneRendererDelegate {
    let scene = SCNScene()
    let pivotNode = SCNNode()
    private let outerBackNode = SCNNode()
    private let outerFrontNode = SCNNode()
    private let innerNode = SCNNode()
    private let bubbleGroup = SCNNode()
    private let frostGroup = SCNNode()
    private let dropletGroup = SCNNode()
    private let meltPoolNode = SCNNode()
    private let steamGroup = SCNNode()
    private let causticNode = SCNNode()

    private let outerBackMaterial = SCNMaterial()
    private let outerFrontMaterial = SCNMaterial()
    private let innerMaterial = SCNMaterial()
    private let bubbleMaterial = SCNMaterial()
    private let dropletMaterial = SCNMaterial()
    private let frostMaterial = SCNMaterial()
    private let meltMaterial = SCNMaterial()
    private let steamMaterial = SCNMaterial()
    private let causticMaterial = SCNMaterial()

    private var bubbleSeeds: [(node: SCNNode, basePos: SIMD3<Float>, speed: Float, phase: Float)] = []
    private var steamNodes: [(node: SCNNode, phase: Float)] = []

    // Rotation & inertial physics state
    private var userOrientation = simd_quatf(angle: 0, axis: SIMD3(0, 1, 0))
    private let restOrientation: simd_quatf = {
        let qy = simd_quatf(angle: -0.60, axis: SIMD3(0, 1, 0))
        let qx = simd_quatf(angle: 0.42, axis: SIMD3(1, 0, 0))
        return qx * qy
    }()
    private var angularVelocity = SIMD2<Float>(0, 0)
    private var isDragging = false
    private var lastFrameTime: TimeInterval = 0
    private var idleTime: Float = 0

    private var currentProfile: CrystalThermalProfile
    var animated: Bool = true
    var useGyro: Bool = true

    init(temperature: Double) {
        self.currentProfile = CrystalThermalProfile.forTemperature(temperature)
        super.init()
        buildScene()
        applyProfile(currentProfile)
    }

    private func configureShaderMaterial(
        _ m: SCNMaterial,
        fragment: String,
        cullMode: SCNCullMode = .back,
        doubleSided: Bool = false,
        writesDepth: Bool = false,
        bindTexcoord: Bool = false
    ) {
        m.lightingModel = .constant
        m.diffuse.contents = bindTexcoord ? CrystalAssets.white2x2Image : UIColor.white
        m.cullMode = cullMode
        m.isDoubleSided = doubleSided
        m.writesToDepthBuffer = writesDepth
        m.readsFromDepthBuffer = true
        m.blendMode = .alpha
        m.transparency = 0.99
        m.shaderModifiers = [.fragment: fragment]
    }

    private func buildScene() {
        scene.background.contents = UIColor.clear

        let cameraNode = SCNNode()
        let camera = SCNCamera()
        camera.fieldOfView = 33
        camera.zNear = 0.2
        camera.zFar = 30
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0.12, 5.25)
        scene.rootNode.addChildNode(cameraNode)

        // 0. Soft colored optical caustic bounce underneath the floating crystal
        causticMaterial.lightingModel = .constant
        causticMaterial.isDoubleSided = true
        causticMaterial.writesToDepthBuffer = false
        causticMaterial.blendMode = .alpha
        let causticPlane = SCNPlane(width: 2.45, height: 2.45)
        causticPlane.materials = [causticMaterial]
        causticNode.geometry = causticPlane
        causticNode.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        causticNode.position = SCNVector3(0, -1.16, 0)
        causticNode.renderingOrder = 0
        scene.rootNode.addChildNode(causticNode)

        // Pivot holds the 360° rotatable 3D crystal assembly
        userOrientation = restOrientation
        pivotNode.simdOrientation = restOrientation
        scene.rootNode.addChildNode(pivotNode)

        // 1. Back-face internal glass refraction pass (crisp back 12 edges visible through the clear crystal!)
        configureShaderMaterial(
            outerBackMaterial,
            fragment: CrystalAssets.outerBackFragmentShader,
            cullMode: .front,
            writesDepth: false,
            bindTexcoord: true
        )
        let backGeo = CrystalAssets.outerShellGeometry.copy() as! SCNGeometry
        backGeo.materials = [outerBackMaterial]
        outerBackNode.geometry = backGeo
        outerBackNode.renderingOrder = 1
        pivotNode.addChildNode(outerBackNode)

        // 2. Inner translucent glowing thermal crystal nucleus
        configureShaderMaterial(
            innerMaterial,
            fragment: CrystalAssets.innerCoreFragmentShader,
            cullMode: .back,
            writesDepth: true,
            bindTexcoord: true
        )
        let innerGeo = CrystalAssets.innerCoreGeometry.copy() as! SCNGeometry
        innerGeo.materials = [innerMaterial]
        innerNode.geometry = innerGeo
        innerNode.renderingOrder = 2
        pivotNode.addChildNode(innerNode)

        // 3. 18 suspended 3D glistening internal air bubbles
        configureShaderMaterial(
            bubbleMaterial,
            fragment: CrystalAssets.bubbleFragmentShader,
            cullMode: .back,
            writesDepth: false
        )
        let coords: [(Float, Float, Float, Float)] = [
            (-0.46, 0.32, 0.56, 0.044), (0.42, 0.36, 0.48, 0.038),
            (-0.24, -0.34, 0.62, 0.034), (0.52, -0.22, 0.44, 0.046),
            (0.16, 0.58, -0.30, 0.036), (-0.54, -0.06, -0.36, 0.040),
            (0.30, -0.50, -0.40, 0.034), (-0.18, 0.48, 0.54, 0.028),
            (0.58, 0.16, -0.32, 0.032), (-0.40, -0.46, 0.28, 0.038),
            (0.08, -0.14, 0.72, 0.032), (-0.58, 0.34, -0.14, 0.034),
            (0.34, 0.58, 0.16, 0.026), (-0.10, -0.58, -0.28, 0.036),
            (0.46, -0.40, 0.42, 0.028), (-0.34, 0.22, -0.60, 0.034),
            (0.24, 0.18, 0.70, 0.026), (-0.42, 0.52, 0.22, 0.028),
        ]
        for (i, c) in coords.enumerated() {
            let sphere = SCNSphere(radius: CGFloat(c.3))
            sphere.segmentCount = 14
            sphere.materials = [bubbleMaterial]
            let n = SCNNode(geometry: sphere)
            n.position = SCNVector3(c.0, c.1, c.2)
            n.renderingOrder = 3
            bubbleGroup.addChildNode(n)
            bubbleSeeds.append((n, SIMD3(c.0, c.1, c.2), 0.45 + Float(i % 5) * 0.18, Float(i) * 0.72))
        }
        pivotNode.addChildNode(bubbleGroup)

        // 4. Outer front-face diamond borosilicate optical glass shell
        configureShaderMaterial(
            outerFrontMaterial,
            fragment: CrystalAssets.outerFrontFragmentShader,
            cullMode: .back,
            writesDepth: false,
            bindTexcoord: true
        )
        let frontGeo = CrystalAssets.outerShellGeometry.copy() as! SCNGeometry
        frontGeo.materials = [outerFrontMaterial]
        outerFrontNode.geometry = frontGeo
        outerFrontNode.renderingOrder = 4
        pivotNode.addChildNode(outerFrontNode)

        // 5. Deep-freeze / hard-frost faceted sapphire crystal collar shards (sculptural & bold!)
        configureShaderMaterial(
            frostMaterial,
            fragment: CrystalAssets.accentCrystalFragmentShader,
            cullMode: .back,
            doubleSided: true,
            writesDepth: false
        )
        let shardSpecs: [(SIMD3<Float>, SIMD3<Float>, Float, Float)] = [
            (SIMD3(-0.84, -0.66, 0.56), SIMD3(0.32, 0.18, 0.62), 0.66, 0.21),
            (SIMD3(0.84, -0.64, 0.52), SIMD3(0.28, -0.18, -0.64), 0.62, 0.20),
            (SIMD3(0.06, -0.82, 0.80), SIMD3(0.68, 0.0, -0.08), 0.54, 0.19),
            (SIMD3(-0.74, -0.64, -0.66), SIMD3(-0.42, 0.20, 0.58), 0.58, 0.19),
            (SIMD3(0.72, -0.64, -0.62), SIMD3(-0.38, -0.20, -0.58), 0.56, 0.18),
            (SIMD3(-0.92, 0.54, 0.46), SIMD3(0.22, 0.0, 1.05), 0.48, 0.16),
            (SIMD3(0.90, 0.52, -0.34), SIMD3(-0.24, 0.1, -1.02), 0.44, 0.15),
            (SIMD3(-0.18, 0.88, -0.44), SIMD3(-0.48, 0.0, 0.22), 0.44, 0.15),
        ]
        for s in shardSpecs {
            let geo = CrystalAssets.makeFrostShard(height: s.2, radius: s.3)
            geo.materials = [frostMaterial]
            let n = SCNNode(geometry: geo)
            n.simdPosition = s.0
            n.simdEulerAngles = s.1
            n.renderingOrder = 5
            frostGroup.addChildNode(n)
        }
        pivotNode.addChildNode(frostGroup)

        // 6. Early-thaw / warming bold glistening condensation water droplets clinging to crystal faces
        configureShaderMaterial(
            dropletMaterial,
            fragment: CrystalAssets.dropletFragmentShader,
            cullMode: .back,
            writesDepth: false
        )
        let drops: [(Float, Float, Float, Float)] = [
            (0.96, 0.22, 0.34, 0.086), (0.96, -0.28, -0.10, 0.068),
            (-0.96, -0.10, 0.42, 0.078), (0.32, -0.08, 0.96, 0.084),
            (-0.36, 0.32, 0.95, 0.066), (0.06, -0.46, 0.95, 0.074),
            (-0.22, -0.95, 0.44, 0.074), (0.48, 0.28, -0.95, 0.068),
            (0.95, 0.54, -0.24, 0.062), (-0.52, -0.40, 0.92, 0.064),
        ]
        for d in drops {
            let g = SCNSphere(radius: CGFloat(d.3))
            g.segmentCount = 16
            g.materials = [dropletMaterial]
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(d.0, d.1, d.2)
            n.scale = SCNVector3(0.84, 1.24, 0.84)
            n.renderingOrder = 5
            dropletGroup.addChildNode(n)
        }
        pivotNode.addChildNode(dropletGroup)

        // 7. Translucent jewel melt pool halo beneath warm/boiling crystal
        configureShaderMaterial(
            meltMaterial,
            fragment: CrystalAssets.accentCrystalFragmentShader,
            cullMode: .back,
            doubleSided: true,
            writesDepth: false
        )
        let poolGeo = SCNCylinder(radius: 1.32, height: 0.044)
        poolGeo.radialSegmentCount = 48
        poolGeo.materials = [meltMaterial]
        meltPoolNode.geometry = poolGeo
        meltPoolNode.position = SCNVector3(0, -1.08, 0)
        meltPoolNode.renderingOrder = 0
        scene.rootNode.addChildNode(meltPoolNode)

        // 8. Boiling blown-glass translucent ascending vapor ribbons rising cleanly above the top face
        configureShaderMaterial(
            steamMaterial,
            fragment: CrystalAssets.accentCrystalFragmentShader,
            cullMode: .back,
            doubleSided: true,
            writesDepth: false
        )
        let steamOffsets: [(Float, Float, Float, Float)] = [
            (-0.38, 0.14, 0.0, 0.92),
            (-0.04, -0.10, 1.7, 1.04),
            (0.32, 0.10, 3.4, 0.88),
            (0.14, 0.24, 4.9, 0.78),
        ]
        for s in steamOffsets {
            let geo = CrystalAssets.makeVaporRibbon(height: s.3, sway: 0.16, phase: s.2)
            geo.materials = [steamMaterial]
            let n = SCNNode(geometry: geo)
            n.position = SCNVector3(s.0, 0.74, s.1)
            n.renderingOrder = 5
            steamGroup.addChildNode(n)
            steamNodes.append((n, s.2))
        }
        scene.rootNode.addChildNode(steamGroup)
    }

    func updateTemperature(_ temperature: Double) {
        let next = CrystalThermalProfile.forTemperature(temperature)
        guard abs(next.temperature - currentProfile.temperature) > 0.15 else { return }
        currentProfile = next
        applyProfile(next)
    }

    private func applyProfile(_ p: CrystalThermalProfile) {
        let shellV = NSValue(scnVector3: SCNVector3(p.shellTint.x, p.shellTint.y, p.shellTint.z))
        let rimV = NSValue(scnVector3: SCNVector3(p.rimTint.x, p.rimTint.y, p.rimTint.z))
        let coreV = NSValue(scnVector3: SCNVector3(p.coreColor.x, p.coreColor.y, p.coreColor.z))
        let glowV = NSValue(scnVector3: SCNVector3(p.coreGlow.x, p.coreGlow.y, p.coreGlow.z))
        let zeroGyro = NSValue(cgPoint: .zero)

        outerBackMaterial.setValue(shellV, forKey: "u_tintColor")
        outerBackMaterial.setValue(rimV, forKey: "u_rimColor")
        outerBackMaterial.setValue(zeroGyro, forKey: "u_gyroShift")

        outerFrontMaterial.setValue(shellV, forKey: "u_tintColor")
        outerFrontMaterial.setValue(rimV, forKey: "u_rimColor")
        outerFrontMaterial.setValue(NSNumber(value: p.frostStrength), forKey: "u_frost")
        outerFrontMaterial.setValue(zeroGyro, forKey: "u_gyroShift")

        innerMaterial.setValue(coreV, forKey: "u_coreColor")
        innerMaterial.setValue(glowV, forKey: "u_coreGlow")
        innerMaterial.setValue(zeroGyro, forKey: "u_gyroShift")

        bubbleMaterial.setValue(rimV, forKey: "u_rimColor")
        bubbleMaterial.setValue(zeroGyro, forKey: "u_gyroShift")

        dropletMaterial.setValue(rimV, forKey: "u_rimColor")
        dropletMaterial.setValue(zeroGyro, forKey: "u_gyroShift")

        causticMaterial.diffuse.contents = CrystalAssets.makeCausticImage(color: p.coreColor, strength: 0.24)

        frostGroup.isHidden = p.frostStrength < 0.05
        frostMaterial.setValue(coreV, forKey: "u_coreColor")
        frostMaterial.setValue(glowV, forKey: "u_coreGlow")
        frostMaterial.setValue(NSNumber(value: 0.35 + p.frostStrength * 0.65), forKey: "u_alphaScale")
        let frostScale = 0.72 + p.frostStrength * 0.36
        frostGroup.scale = SCNVector3(frostScale, frostScale, frostScale)

        dropletGroup.isHidden = p.dropletStrength < 0.05
        dropletGroup.opacity = CGFloat(0.45 + p.dropletStrength * 0.55)

        meltPoolNode.isHidden = p.meltPoolStrength < 0.05
        meltMaterial.setValue(coreV, forKey: "u_coreColor")
        meltMaterial.setValue(glowV, forKey: "u_coreGlow")
        meltMaterial.setValue(NSNumber(value: 0.35 + p.meltPoolStrength * 0.52), forKey: "u_alphaScale")
        let poolScale = 0.76 + p.meltPoolStrength * 0.32
        meltPoolNode.scale = SCNVector3(poolScale, 1.0, poolScale)

        steamGroup.isHidden = p.steamStrength < 0.05
        steamMaterial.setValue(coreV, forKey: "u_coreColor")
        steamMaterial.setValue(glowV, forKey: "u_coreGlow")
        steamMaterial.setValue(NSNumber(value: 0.45 + p.steamStrength * 0.52), forKey: "u_alphaScale")
    }

    // MARK: - Interactive 360° Finger Rotation & Impulse

    func beginDrag() {
        isDragging = true
        angularVelocity = .zero
    }

    func dragDelta(dx: Float, dy: Float) {
        let yaw = simd_quatf(angle: dx * 0.0115, axis: SIMD3(0, 1, 0))
        let pitch = simd_quatf(angle: dy * 0.0115, axis: SIMD3(1, 0, 0))
        userOrientation = simd_normalize(pitch * yaw * userOrientation)
        pivotNode.simdOrientation = userOrientation
    }

    func endDrag(vx: Float, vy: Float) {
        isDragging = false
        angularVelocity = SIMD2(
            min(max(vx * 0.0042, -9.0), 9.0),
            min(max(vy * 0.0042, -9.0), 9.0)
        )
    }

    func triggerPlayfulSpin() {
        isDragging = false
        angularVelocity = SIMD2(7.5, -2.4)
    }

    // MARK: - Per-Frame Animation & Real-Time Gyroscope Lighting

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt: Float = lastFrameTime == 0 ? (1.0 / 60.0) : Float(min(max(time - lastFrameTime, 0.001), 0.05))
        lastFrameTime = time
        guard animated else { return }

        idleTime += dt

        let gyro: SIMD2<Float> = useGyro ? CrystalGyroProvider.shared.tilt : .zero
        let gx = CGFloat(gyro.x + sin(idleTime * 0.75) * 0.14)
        let gy = CGFloat(gyro.y + cos(idleTime * 0.58) * 0.12)
        let gyroVal = NSValue(cgPoint: CGPoint(x: gx, y: gy))

        outerFrontMaterial.setValue(gyroVal, forKey: "u_gyroShift")
        outerBackMaterial.setValue(gyroVal, forKey: "u_gyroShift")
        innerMaterial.setValue(gyroVal, forKey: "u_gyroShift")
        bubbleMaterial.setValue(gyroVal, forKey: "u_gyroShift")
        dropletMaterial.setValue(gyroVal, forKey: "u_gyroShift")

        if !isDragging {
            let speed = simd_length(angularVelocity)
            if speed > 0.04 {
                let yaw = simd_quatf(angle: angularVelocity.x * dt, axis: SIMD3(0, 1, 0))
                let pitch = simd_quatf(angle: angularVelocity.y * dt, axis: SIMD3(1, 0, 0))
                userOrientation = simd_normalize(pitch * yaw * userOrientation)
                let decay = pow(0.14, dt)
                angularVelocity *= decay
            } else {
                angularVelocity = .zero
                let swayYaw = simd_quatf(angle: sin(idleTime * 0.65) * 0.22 + gyro.x * 0.24, axis: SIMD3(0, 1, 0))
                let swayPitch = simd_quatf(angle: cos(idleTime * 0.48) * 0.09 - gyro.y * 0.20, axis: SIMD3(1, 0, 0))
                let target = simd_normalize(swayPitch * swayYaw * restOrientation)
                userOrientation = simd_slerp(userOrientation, target, min(1.0, dt * 0.95))
            }
            pivotNode.simdOrientation = userOrientation
        }

        pivotNode.position.y = sin(idleTime * 1.45) * 0.055

        let corePulse = 1.0 + sin(idleTime * (1.8 + currentProfile.steamStrength * 2.6)) * (0.018 + currentProfile.steamStrength * 0.025)
        innerNode.scale = SCNVector3(corePulse, corePulse, corePulse)

        let bSpeed = currentProfile.bubbleSpeed
        for b in bubbleSeeds {
            let rise = sin(idleTime * bSpeed + b.phase) * (0.04 + currentProfile.steamStrength * 0.09)
            let drift = cos(idleTime * bSpeed * 0.7 + b.phase) * 0.025
            b.node.position = SCNVector3(b.basePos.x + drift, b.basePos.y + rise, b.basePos.z)
        }

        if !steamGroup.isHidden {
            for s in steamNodes {
                s.node.eulerAngles.y = sin(idleTime * 2.1 + s.phase) * 0.35
                s.node.position.y = 0.74 + sin(idleTime * 2.8 + s.phase) * 0.05
            }
        }
    }
}

// MARK: - Synchronous Offscreen Snapshot Cache (for Static Cards, Glossary, Settings & ImageRenderer)

@MainActor
public enum CrystalIceSnapshotCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 48
        return c
    }()

    public static func snapshot(temperature: Double, pixelSize: Int = 384) -> UIImage {
        let bucket = Int((temperature / 2.0).rounded()) * 2
        let key = "crystal-v3-\(bucket)-\(pixelSize)" as NSString
        if let hit = cache.object(forKey: key) {
            return hit
        }

        let ctrl = CrystalIceSceneController(temperature: Double(bucket))
        ctrl.animated = false
        ctrl.useGyro = false

        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = ctrl.scene
        renderer.autoenablesDefaultLighting = false
        let img = renderer.snapshot(
            atTime: 0,
            with: CGSize(width: pixelSize, height: pixelSize),
            antialiasingMode: .multisampling4X
        )
        cache.setObject(img, forKey: key)
        return img
    }
}

// MARK: - SwiftUI Interactive Real-Time 3D Crystal View

public struct CrystalIceSceneView: UIViewRepresentable {
    public let temperature: Double
    public var animated: Bool = true
    public var interactive: Bool = true
    public var onInteract: (() -> Void)? = nil

    public init(
        temperature: Double,
        animated: Bool = true,
        interactive: Bool = true,
        onInteract: (() -> Void)? = nil
    ) {
        self.temperature = temperature
        self.animated = animated
        self.interactive = interactive
        self.onInteract = onInteract
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(temperature: temperature, onInteract: onInteract)
    }

    public func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.scene = context.coordinator.controller.scene
        view.delegate = context.coordinator.controller
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isPlaying = animated
        view.rendersContinuously = animated

        if interactive {
            let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
            pan.maximumNumberOfTouches = 1
            pan.cancelsTouchesInView = true
            pan.delegate = context.coordinator
            view.addGestureRecognizer(pan)

            let dblTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
            dblTap.numberOfTapsRequired = 2
            view.addGestureRecognizer(dblTap)
        }

        context.coordinator.setGyroActive(animated)
        return view
    }

    public func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.onInteract = onInteract
        context.coordinator.controller.updateTemperature(temperature)
        context.coordinator.controller.animated = animated
        context.coordinator.setGyroActive(animated)
        view.isPlaying = animated
        view.rendersContinuously = animated
    }

    public static func dismantleUIView(_ uiView: SCNView, coordinator: Coordinator) {
        coordinator.setGyroActive(false)
        uiView.isPlaying = false
        uiView.rendersContinuously = false
        uiView.delegate = nil
    }

    public final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let controller: CrystalIceSceneController
        var onInteract: (() -> Void)?
        private var gyroAcquired = false
        private let haptic = UIImpactFeedbackGenerator(style: .light)

        init(temperature: Double, onInteract: (() -> Void)?) {
            self.controller = CrystalIceSceneController(temperature: temperature)
            self.onInteract = onInteract
            super.init()
        }

        public func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }

        @MainActor
        func setGyroActive(_ active: Bool) {
            if active && !gyroAcquired {
                gyroAcquired = true
                CrystalGyroProvider.shared.acquire()
            } else if !active && gyroAcquired {
                gyroAcquired = false
                CrystalGyroProvider.shared.release()
            }
        }

        @objc func handlePan(_ gr: UIPanGestureRecognizer) {
            guard let view = gr.view else { return }
            switch gr.state {
            case .began:
                haptic.prepare()
                controller.beginDrag()
                onInteract?()
            case .changed:
                let tr = gr.translation(in: view)
                gr.setTranslation(.zero, in: view)
                controller.dragDelta(dx: Float(tr.x), dy: Float(tr.y))
            case .ended, .cancelled:
                let vel = gr.velocity(in: view)
                controller.endDrag(vx: Float(vel.x), vy: Float(vel.y))
                if hypot(vel.x, vel.y) > 220 {
                    haptic.impactOccurred(intensity: 0.55)
                }
            default:
                break
            }
        }

        @objc func handleDoubleTap(_ gr: UITapGestureRecognizer) {
            haptic.impactOccurred(intensity: 0.72)
            controller.triggerPlayfulSpin()
            onInteract?()
        }
    }
}
