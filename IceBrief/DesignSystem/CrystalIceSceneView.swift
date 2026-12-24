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
    /// Outer glass tint RGB (0...1)
    public let shellTint: SIMD3<Float>
    /// Grazing edge Fresnel highlight RGB (0...1)
    public let rimTint: SIMD3<Float>
    /// Inner translucent glowing core base RGB (0...1)
    public let coreColor: SIMD3<Float>
    /// Inner core warm/cool luminance RGB (0...1)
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

        // Smooth piecewise-linear color stops across -50° ... +50°
        struct Stop {
            let temp: Double
            let shell: SIMD3<Float>
            let rim: SIMD3<Float>
            let core: SIMD3<Float>
            let glow: SIMD3<Float>
        }

        let stops: [Stop] = [
            // -50° Deep Freeze: vivid sapphire-ice diamond crystal
            Stop(
                temp: -50,
                shell: SIMD3(0.62, 0.85, 1.00),
                rim: SIMD3(0.32, 0.68, 1.00),
                core: SIMD3(0.16, 0.48, 0.98),
                glow: SIMD3(0.38, 0.72, 1.00)
            ),
            // -22° Hard Frost: luminous glacier cobalt-sky
            Stop(
                temp: -22,
                shell: SIMD3(0.70, 0.90, 1.00),
                rim: SIMD3(0.35, 0.78, 1.00),
                core: SIMD3(0.16, 0.64, 0.99),
                glow: SIMD3(0.45, 0.84, 1.00)
            ),
            // -10° Light Chill: pure sky crystal
            Stop(
                temp: -10,
                shell: SIMD3(0.78, 0.95, 1.00),
                rim: SIMD3(0.38, 0.86, 1.00),
                core: SIMD3(0.18, 0.76, 0.99),
                glow: SIMD3(0.52, 0.90, 1.00)
            ),
            // 0° Ice Point: diamond seafoam-aqua clarity
            Stop(
                temp: 0,
                shell: SIMD3(0.76, 0.98, 0.96),
                rim: SIMD3(0.24, 0.90, 0.86),
                core: SIMD3(0.12, 0.84, 0.80),
                glow: SIMD3(0.46, 0.96, 0.92)
            ),
            // +10° Early Thaw: sunlit honey-gold crystal
            Stop(
                temp: 10,
                shell: SIMD3(1.00, 0.93, 0.82),
                rim: SIMD3(1.00, 0.72, 0.34),
                core: SIMD3(1.00, 0.62, 0.22),
                glow: SIMD3(1.00, 0.82, 0.48)
            ),
            // +24° Warming: glowing sunset-coral quartz
            Stop(
                temp: 24,
                shell: SIMD3(1.00, 0.86, 0.80),
                rim: SIMD3(1.00, 0.54, 0.36),
                core: SIMD3(1.00, 0.44, 0.26),
                glow: SIMD3(1.00, 0.68, 0.50)
            ),
            // +50° Boiling: incandescent ruby-peach crystal
            Stop(
                temp: 50,
                shell: SIMD3(1.00, 0.82, 0.82),
                rim: SIMD3(1.00, 0.38, 0.42),
                core: SIMD3(0.98, 0.28, 0.36),
                glow: SIMD3(1.00, 0.58, 0.54)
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

        let frostStrength = Float(min(max((-t - 10.0) / 30.0, 0.0), 1.0))
        let dropletStrength = Float(min(max((t - 4.0) / 14.0, 0.0), 1.0))
        let meltPoolStrength = Float(min(max((t - 12.0) / 18.0, 0.0), 1.0))
        let steamStrength = Float(min(max((t - 26.0) / 18.0, 0.0), 1.0))
        let bubbleSpeed = Float(0.25 + min(max((t + 20.0) / 70.0, 0.0), 1.0) * 1.45)

        let auraHex: Int = {
            switch band {
            case .deepFreeze: return 0x3170F2
            case .hardFrost: return 0x1696F0
            case .lightChill: return 0x38B6FF
            case .icePoint: return 0x0EC0B4
            case .earlyThaw: return 0xFF9F1A
            case .warming: return 0xFF6A36
            case .boiling: return 0xF04458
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
            // Neutral upright handheld phone has gravity.y ≈ -0.62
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

// MARK: - Procedural High-Key Studio HDRI Environment & Optical Crystal Meshes

private enum CrystalAssets {
    /// Ultra-bright pure-white jewelry studio dome (ZERO dark areas so glass stays jewel-bright on #FFFFFF).
    static let studioEnvironment: UIImage = {
        let w = 512
        let h = 256
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let cs = CGColorSpaceCreateDeviceRGB()

            // Luminous bright-white top-to-bottom pearl studio base
            let baseColors = [
                UIColor(red: 0.99, green: 1.00, blue: 1.00, alpha: 1).cgColor,
                UIColor(red: 0.92, green: 0.97, blue: 1.00, alpha: 1).cgColor,
                UIColor(red: 0.98, green: 0.99, blue: 1.00, alpha: 1).cgColor,
                UIColor(red: 0.93, green: 0.96, blue: 1.00, alpha: 1).cgColor,
            ] as CFArray
            if let grad = CGGradient(colorsSpace: cs, colors: baseColors, locations: [0.0, 0.35, 0.65, 1.0]) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: h), options: [])
            }

            // Crisp studio softbox strips creating sharp optical edge highlights
            func softbox(_ rect: CGRect, color: UIColor, radius: CGFloat) {
                cg.saveGState()
                let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
                cg.setFillColor(color.cgColor)
                cg.addPath(path.cgPath)
                cg.fillPath()
                cg.restoreGState()
            }

            // Overhead pure-white key light bar
            softbox(CGRect(x: 34, y: 18, width: 200, height: 54), color: .white, radius: 24)
            // Right cyan-ice specular strip
            softbox(CGRect(x: 292, y: 36, width: 174, height: 64), color: UIColor(red: 0.88, green: 0.98, blue: 1.00, alpha: 1), radius: 26)
            // Equatorial wrap highlight strips (catches vertical beveled cube corners!)
            softbox(CGRect(x: 18, y: 112, width: 148, height: 32), color: .white, radius: 14)
            softbox(CGRect(x: 215, y: 106, width: 132, height: 36), color: UIColor(red: 0.96, green: 0.93, blue: 1.00, alpha: 1), radius: 16)
            softbox(CGRect(x: 382, y: 114, width: 112, height: 30), color: .white, radius: 14)
            // Soft bottom bounce glow
            softbox(CGRect(x: 60, y: 182, width: 392, height: 48), color: UIColor(red: 0.96, green: 0.99, blue: 1.00, alpha: 1), radius: 22)
        }
    }()

    /// Procedurally sculpted superellipsoid chamfered crystal cube (smooth normals, crisp optical bevels).
    static func makeSuperellipsoidGeometry(
        radius: Float,
        exponent: Float,
        uSegments: Int = 44,
        vSegments: Int = 32,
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

        let normExp = max(0.25, 2.0 - exponent)

        for iv in 0...vSegments {
            let vf = Float(iv) / Float(vSegments)
            // Slight pole inset avoids degenerate zero-length normals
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

                vertices.append(SCNVector3(px, py, pz))
                normals.append(SCNVector3(nx, ny, nz))
                uvs.append(CGPoint(x: CGFloat(uf), y: CGFloat(vf)))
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

    /// Faceted 3D hexagonal crystal shard for deep-freeze glacial collar.
    static func makeFrostShard(height: Float, radius: Float) -> SCNGeometry {
        let pyramid = SCNCone(topRadius: 0.0, bottomRadius: CGFloat(radius), height: CGFloat(height))
        pyramid.radialSegmentCount = 6
        return pyramid
    }

    /// Tapered twisted 3D glass ribbon for boiling translucent vapor curls.
    static func makeVaporRibbon(height: Float, sway: Float, phase: Float) -> SCNGeometry {
        let segs = 22
        let widthBase: Float = 0.048
        var verts: [SCNVector3] = []
        var norms: [SCNVector3] = []
        var indices: [UInt32] = []

        for i in 0...segs {
            let t = Float(i) / Float(segs)
            let y = t * height
            let taper = sin(t * Float.pi)
            let w = widthBase * (0.18 + 0.82 * taper)
            let cx = sin(t * 4.4 + phase) * sway * (0.25 + 0.75 * t)
            let cz = cos(t * 3.8 + phase) * sway * 0.65 * (0.25 + 0.75 * t)
            let angle = t * 2.2 + phase
            let dx = cos(angle) * w
            let dz = sin(angle) * w

            verts.append(SCNVector3(cx - dx, y, cz - dz))
            verts.append(SCNVector3(cx + dx, y, cz + dz))
            let n = SCNVector3(-sin(angle), 0.15, cos(angle))
            norms.append(n)
            norms.append(n)
        }

        for i in 0..<segs {
            let base = UInt32(i * 2)
            indices.append(contentsOf: [base, base + 1, base + 3, base, base + 3, base + 2])
        }

        let vSrc = SCNGeometrySource(vertices: verts)
        let nSrc = SCNGeometrySource(normals: norms)
        let elem = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: [vSrc, nSrc], elements: [elem])
    }

    static let outerShellGeometry: SCNGeometry = makeSuperellipsoidGeometry(
        radius: 0.96,
        exponent: 0.36,
        uSegments: 44,
        vSegments: 32,
        organicRipple: 0.008
    )

    static let innerCoreGeometry: SCNGeometry = makeSuperellipsoidGeometry(
        radius: 0.56,
        exponent: 0.52,
        uSegments: 32,
        vSegments: 24,
        organicRipple: 0.014
    )

    /// Metal surface shader for crystal-clear borosilicate glass with rainbow Fresnel dispersion & gyro specular glints.
    static let outerShellSurfaceShader: String = """
    #pragma arguments
    float3 u_tintColor;
    float3 u_rimColor;
    float2 u_gyroShift;
    float u_frost;
    #pragma body
    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float ndotv = clamp(dot(n, v), 0.0, 1.0);
    float fresnel = pow(1.0 - ndotv, 2.35);
    float razorRim = pow(1.0 - ndotv, 5.0);

    float3 light1 = normalize(float3(0.46 + u_gyroShift.x * 0.72, 0.70 + u_gyroShift.y * 0.58, 0.56));
    float3 h1 = normalize(light1 + v);
    float spec1 = pow(clamp(dot(n, h1), 0.0, 1.0), 72.0);

    float3 light2 = normalize(float3(-0.66 - u_gyroShift.x * 0.52, -0.22 + u_gyroShift.y * 0.45, 0.72));
    float3 h2 = normalize(light2 + v);
    float spec2 = pow(clamp(dot(n, h2), 0.0, 1.0), 34.0);

    float3 light3 = normalize(float3(0.18 - u_gyroShift.y * 0.40, -0.78, 0.60));
    float3 h3 = normalize(light3 + v);
    float spec3 = pow(clamp(dot(n, h3), 0.0, 1.0), 22.0);

    // Prismatic optical dispersion along grazing crystal facets
    float p = n.x * 2.2 + n.y * 1.7 + u_gyroShift.x * 2.0 + u_gyroShift.y * 1.4;
    float3 prism = float3(
        0.58 + 0.42 * sin(p),
        0.66 + 0.34 * sin(p + 2.094),
        0.78 + 0.22 * sin(p + 4.188)
    );

    float3 edgeColor = mix(u_rimColor, prism, 0.45);
    float3 frostBoost = float3(0.84, 0.94, 1.0) * u_frost * (0.14 + fresnel * 0.22);

    _surface.diffuse.rgb = mix(float3(0.97, 0.995, 1.0), u_tintColor, 0.26 + fresnel * 0.42);
    _surface.emission.rgb += edgeColor * fresnel * 0.62
        + float3(1.0, 1.0, 1.0) * (razorRim * 0.68 + spec1 * 1.35 + spec2 * 0.52 + spec3 * 0.28)
        + frostBoost;
    _surface.diffuse.a = clamp(0.15 + fresnel * 0.68 + spec1 * 0.55 + u_frost * 0.12, 0.14, 0.94);
    """

    /// Metal surface shader for the luminous inner translucent crystal core (bright velvet inner glow, zero black shadows).
    static let innerCoreSurfaceShader: String = """
    #pragma arguments
    float3 u_coreColor;
    float3 u_coreGlow;
    float2 u_gyroShift;
    #pragma body
    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float ndotv = clamp(dot(n, v), 0.0, 1.0);
    float rim = pow(1.0 - ndotv, 2.2);

    float3 light = normalize(float3(0.40 + u_gyroShift.x * 0.55, 0.72 + u_gyroShift.y * 0.45, 0.58));
    float spec = pow(clamp(dot(n, normalize(light + v)), 0.0, 1.0), 42.0);

    // Translucent jewel interior: brighter soft core center, rich saturated edges
    _surface.diffuse.rgb = mix(u_coreGlow, u_coreColor, 0.35 + rim * 0.65);
    _surface.emission.rgb += mix(u_coreGlow, u_coreColor, 0.45) * (0.42 + rim * 0.34)
        + float3(1.0, 1.0, 1.0) * (spec * 0.72 + pow(ndotv, 2.6) * 0.16);
    _surface.diffuse.a = clamp(0.76 + rim * 0.18, 0.74, 0.94);
    """
}

// MARK: - Complete Real-Time 3D Crystal Scene Controller

final class CrystalIceSceneController: NSObject, SCNSceneRendererDelegate {
    let scene = SCNScene()
    let pivotNode = SCNNode()
    private let outerNode = SCNNode()
    private let innerNode = SCNNode()
    private let bubbleGroup = SCNNode()
    private let frostGroup = SCNNode()
    private let dropletGroup = SCNNode()
    private let meltPoolNode = SCNNode()
    private let steamGroup = SCNNode()
    private let keyLightNode = SCNNode()
    private let rimLightNode = SCNNode()

    private let outerMaterial = SCNMaterial()
    private let innerMaterial = SCNMaterial()
    private let meltMaterial = SCNMaterial()
    private let steamMaterial = SCNMaterial()
    private let frostMaterial = SCNMaterial()

    private var bubbleSeeds: [(node: SCNNode, basePos: SIMD3<Float>, speed: Float, phase: Float)] = []
    private var steamNodes: [(node: SCNNode, phase: Float)] = []

    // Rotation & inertial physics state
    private var userOrientation = simd_quatf(angle: 0, axis: SIMD3(0, 1, 0))
    private let restOrientation: simd_quatf = {
        let qy = simd_quatf(angle: -0.62, axis: SIMD3(0, 1, 0))
        let qx = simd_quatf(angle: 0.44, axis: SIMD3(1, 0, 0))
        return qx * qy
    }()
    private var angularVelocity = SIMD2<Float>(0, 0) // rad/s (yaw, pitch)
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

    private func buildScene() {
        scene.background.contents = UIColor.clear
        scene.lightingEnvironment.contents = CrystalAssets.studioEnvironment
        scene.lightingEnvironment.intensity = 1.65

        // Camera framed cleanly with generous margin for 360° spin & boiling vapor curls
        let cameraNode = SCNNode()
        let camera = SCNCamera()
        camera.fieldOfView = 32
        camera.zNear = 0.2
        camera.zFar = 30
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0.08, 4.95)
        scene.rootNode.addChildNode(cameraNode)

        // Bright high-key studio lighting rig (orbiting subtly with gyroscope!)
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor(white: 1.0, alpha: 1.0)
        ambient.light?.intensity = 520
        scene.rootNode.addChildNode(ambient)

        keyLightNode.light = SCNLight()
        keyLightNode.light?.type = .directional
        keyLightNode.light?.color = UIColor.white
        keyLightNode.light?.intensity = 980
        keyLightNode.eulerAngles = SCNVector3(-0.62, 0.55, 0)
        scene.rootNode.addChildNode(keyLightNode)

        rimLightNode.light = SCNLight()
        rimLightNode.light?.type = .directional
        rimLightNode.light?.color = UIColor(red: 0.88, green: 0.96, blue: 1.0, alpha: 1.0)
        rimLightNode.light?.intensity = 620
        rimLightNode.eulerAngles = SCNVector3(0.45, -2.35, 0)
        scene.rootNode.addChildNode(rimLightNode)

        // Pivot holds the rotatable 3D crystal assembly
        userOrientation = restOrientation
        pivotNode.simdOrientation = restOrientation
        scene.rootNode.addChildNode(pivotNode)

        // 1. Inner translucent glowing thermal crystal nucleus
        innerMaterial.lightingModel = .physicallyBased
        innerMaterial.diffuse.contents = UIColor(white: 1.0, alpha: 0.92)
        innerMaterial.metalness.contents = 0.02
        innerMaterial.roughness.contents = 0.08
        innerMaterial.clearCoat.contents = 1.0
        innerMaterial.clearCoatRoughness.contents = 0.03
        innerMaterial.isDoubleSided = false
        innerMaterial.transparency = 0.96
        innerMaterial.transparencyMode = .aOne
        innerMaterial.blendMode = .alpha
        innerMaterial.shaderModifiers = [.surface: CrystalAssets.innerCoreSurfaceShader]

        let innerGeo = CrystalAssets.innerCoreGeometry.copy() as! SCNGeometry
        innerGeo.materials = [innerMaterial]
        innerNode.geometry = innerGeo
        innerNode.renderingOrder = 1
        pivotNode.addChildNode(innerNode)

        // 2. 16 suspended 3D glistening air micro-bubbles inside the crystal
        let bubbleMat = SCNMaterial()
        bubbleMat.lightingModel = .physicallyBased
        bubbleMat.diffuse.contents = UIColor(white: 1.0, alpha: 0.85)
        bubbleMat.emission.contents = UIColor(white: 1.0, alpha: 0.55)
        bubbleMat.roughness.contents = 0.02
        bubbleMat.metalness.contents = 0.05
        bubbleMat.transparency = 0.82

        let coords: [(Float, Float, Float, Float)] = [
            (-0.42, 0.28, 0.44, 0.042), (0.38, 0.34, 0.36, 0.036),
            (-0.22, -0.30, 0.52, 0.032), (0.48, -0.18, 0.32, 0.048),
            (0.14, 0.50, -0.26, 0.035), (-0.48, -0.06, -0.32, 0.040),
            (0.26, -0.44, -0.36, 0.034), (-0.16, 0.42, 0.48, 0.026),
            (0.52, 0.14, -0.28, 0.030), (-0.36, -0.42, 0.20, 0.038),
            (0.06, -0.12, 0.64, 0.028), (-0.54, 0.32, -0.12, 0.032),
            (0.32, 0.54, 0.12, 0.024), (-0.08, -0.52, -0.24, 0.036),
            (0.42, -0.36, 0.38, 0.025), (-0.30, 0.18, -0.54, 0.034),
        ]
        for (i, c) in coords.enumerated() {
            let sphere = SCNSphere(radius: CGFloat(c.3))
            sphere.segmentCount = 14
            sphere.materials = [bubbleMat]
            let n = SCNNode(geometry: sphere)
            n.position = SCNVector3(c.0, c.1, c.2)
            n.renderingOrder = 2
            bubbleGroup.addChildNode(n)
            bubbleSeeds.append((n, SIMD3(c.0, c.1, c.2), 0.45 + Float(i % 5) * 0.18, Float(i) * 0.72))
        }
        pivotNode.addChildNode(bubbleGroup)

        // 3. Outer diamond-beveled optical borosilicate crystal shell
        outerMaterial.lightingModel = .physicallyBased
        outerMaterial.diffuse.contents = UIColor(white: 1.0, alpha: 0.99)
        outerMaterial.metalness.contents = 0.02
        outerMaterial.roughness.contents = 0.02
        outerMaterial.clearCoat.contents = 1.0
        outerMaterial.clearCoatRoughness.contents = 0.015
        outerMaterial.fresnelExponent = 2.4
        outerMaterial.transparency = 0.98
        outerMaterial.transparencyMode = .dualLayer
        outerMaterial.blendMode = .alpha
        outerMaterial.writesToDepthBuffer = false
        outerMaterial.isDoubleSided = false
        outerMaterial.shaderModifiers = [.surface: CrystalAssets.outerShellSurfaceShader]

        let outerGeo = CrystalAssets.outerShellGeometry.copy() as! SCNGeometry
        outerGeo.materials = [outerMaterial]
        outerNode.geometry = outerGeo
        outerNode.renderingOrder = 4
        pivotNode.addChildNode(outerNode)

        // 4. Deep-freeze faceted sapphire crystal collar shards (attached to pivot so they spin in 3D!)
        frostMaterial.lightingModel = .physicallyBased
        frostMaterial.diffuse.contents = UIColor(red: 0.76, green: 0.92, blue: 1.0, alpha: 0.82)
        frostMaterial.emission.contents = UIColor(red: 0.46, green: 0.78, blue: 1.0, alpha: 0.38)
        frostMaterial.roughness.contents = 0.08
        frostMaterial.clearCoat.contents = 1.0
        frostMaterial.transparency = 0.84

        let shardSpecs: [(SIMD3<Float>, SIMD3<Float>, Float, Float)] = [
            (SIMD3(-0.76, -0.70, 0.56), SIMD3(0.35, 0.2, 0.55), 0.46, 0.15),
            (SIMD3(0.74, -0.68, 0.52), SIMD3(0.30, -0.2, -0.58), 0.42, 0.14),
            (SIMD3(0.08, -0.82, 0.74), SIMD3(0.65, 0.0, -0.10), 0.36, 0.13),
            (SIMD3(-0.68, -0.64, -0.62), SIMD3(-0.40, 0.2, 0.52), 0.40, 0.13),
            (SIMD3(0.66, -0.66, -0.58), SIMD3(-0.36, -0.2, -0.52), 0.38, 0.13),
            (SIMD3(-0.84, 0.56, 0.42), SIMD3(0.25, 0.0, 0.95), 0.28, 0.10),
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

        // 5. Early-thaw / warming sparkling surface dew droplets clinging to crystal faces
        let dropMat = SCNMaterial()
        dropMat.lightingModel = .physicallyBased
        dropMat.diffuse.contents = UIColor(white: 1.0, alpha: 0.88)
        dropMat.emission.contents = UIColor(red: 1.0, green: 0.96, blue: 0.92, alpha: 0.45)
        dropMat.roughness.contents = 0.02
        dropMat.clearCoat.contents = 1.0
        dropMat.transparency = 0.86

        let drops: [(Float, Float, Float, Float)] = [
            (0.95, 0.18, 0.32, 0.058), (0.94, -0.26, -0.14, 0.044),
            (-0.95, -0.12, 0.38, 0.052), (0.28, -0.10, 0.95, 0.056),
            (-0.34, 0.30, 0.94, 0.042), (0.04, -0.44, 0.93, 0.048),
            (-0.22, -0.94, 0.42, 0.050), (0.44, 0.26, -0.94, 0.044),
        ]
        for d in drops {
            let g = SCNSphere(radius: CGFloat(d.3))
            g.segmentCount = 16
            g.materials = [dropMat]
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(d.0, d.1, d.2)
            n.scale = SCNVector3(0.88, 1.18, 0.88)
            n.renderingOrder = 5
            dropletGroup.addChildNode(n)
        }
        pivotNode.addChildNode(dropletGroup)

        // 6. Translucent jewel melt pool halo floating cleanly underneath when warm/boiling
        meltMaterial.lightingModel = .physicallyBased
        meltMaterial.roughness.contents = 0.06
        meltMaterial.clearCoat.contents = 1.0
        meltMaterial.writesToDepthBuffer = false
        meltMaterial.isDoubleSided = true
        let poolGeo = SCNCylinder(radius: 1.18, height: 0.035)
        poolGeo.radialSegmentCount = 48
        poolGeo.materials = [meltMaterial]
        meltPoolNode.geometry = poolGeo
        meltPoolNode.position = SCNVector3(0, -1.16, 0)
        meltPoolNode.renderingOrder = 0
        scene.rootNode.addChildNode(meltPoolNode)

        // 7. Boiling blown-glass translucent ascending vapor ribbons above crystal
        steamMaterial.lightingModel = .physicallyBased
        steamMaterial.roughness.contents = 0.14
        steamMaterial.clearCoat.contents = 0.85
        steamMaterial.isDoubleSided = true
        steamMaterial.writesToDepthBuffer = false

        let steamOffsets: [(Float, Float, Float)] = [
            (-0.28, 0.12, 0.0),
            (0.06, -0.10, 2.1),
            (0.32, 0.06, 4.2),
        ]
        for s in steamOffsets {
            let geo = CrystalAssets.makeVaporRibbon(height: 0.72, sway: 0.14, phase: s.2)
            geo.materials = [steamMaterial]
            let n = SCNNode(geometry: geo)
            n.position = SCNVector3(s.0, 0.82, s.1)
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
        outerMaterial.setValue(NSValue(scnVector3: SCNVector3(p.shellTint.x, p.shellTint.y, p.shellTint.z)), forKey: "u_tintColor")
        outerMaterial.setValue(NSValue(scnVector3: SCNVector3(p.rimTint.x, p.rimTint.y, p.rimTint.z)), forKey: "u_rimColor")
        outerMaterial.setValue(NSNumber(value: p.frostStrength), forKey: "u_frost")
        outerMaterial.setValue(NSValue(cgPoint: .zero), forKey: "u_gyroShift")
        outerMaterial.roughness.contents = CGFloat(0.025 + p.frostStrength * 0.10)

        innerMaterial.setValue(NSValue(scnVector3: SCNVector3(p.coreColor.x, p.coreColor.y, p.coreColor.z)), forKey: "u_coreColor")
        innerMaterial.setValue(NSValue(scnVector3: SCNVector3(p.coreGlow.x, p.coreGlow.y, p.coreGlow.z)), forKey: "u_coreGlow")
        innerMaterial.setValue(NSValue(cgPoint: .zero), forKey: "u_gyroShift")

        frostGroup.isHidden = p.frostStrength < 0.05
        frostGroup.opacity = CGFloat(p.frostStrength)
        let frostScale = 0.65 + p.frostStrength * 0.45
        frostGroup.scale = SCNVector3(frostScale, frostScale, frostScale)

        dropletGroup.isHidden = p.dropletStrength < 0.05
        dropletGroup.opacity = CGFloat(p.dropletStrength)

        meltPoolNode.isHidden = p.meltPoolStrength < 0.05
        meltMaterial.diffuse.contents = UIColor(
            red: CGFloat(p.coreColor.x),
            green: CGFloat(p.coreColor.y),
            blue: CGFloat(p.coreColor.z),
            alpha: CGFloat(0.32 * p.meltPoolStrength)
        )
        meltMaterial.emission.contents = UIColor(
            red: CGFloat(p.coreGlow.x),
            green: CGFloat(p.coreGlow.y),
            blue: CGFloat(p.coreGlow.z),
            alpha: CGFloat(0.24 * p.meltPoolStrength)
        )
        let poolScale = 0.72 + p.meltPoolStrength * 0.34
        meltPoolNode.scale = SCNVector3(poolScale, 1.0, poolScale)

        steamGroup.isHidden = p.steamStrength < 0.05
        steamMaterial.diffuse.contents = UIColor(
            red: CGFloat(p.coreGlow.x),
            green: CGFloat(p.coreGlow.y),
            blue: CGFloat(p.coreGlow.z),
            alpha: CGFloat(0.54 * p.steamStrength)
        )
        steamMaterial.emission.contents = UIColor(
            red: 1.0,
            green: CGFloat(0.76 + 0.16 * p.steamStrength),
            blue: CGFloat(0.74),
            alpha: CGFloat(0.32 * p.steamStrength)
        )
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

        // Thread-safe read of live iPhone gyroscope tilt on SceneKit's render thread
        let gyro: SIMD2<Float> = useGyro ? CrystalGyroProvider.shared.tilt : .zero

        // Update shader gyro uniform & orbit studio lights dynamically as phone tilts
        let gx = CGFloat(gyro.x + sin(idleTime * 0.75) * 0.14)
        let gy = CGFloat(gyro.y + cos(idleTime * 0.58) * 0.12)
        outerMaterial.setValue(NSValue(cgPoint: CGPoint(x: gx, y: gy)), forKey: "u_gyroShift")
        innerMaterial.setValue(NSValue(cgPoint: CGPoint(x: gx, y: gy)), forKey: "u_gyroShift")

        keyLightNode.eulerAngles = SCNVector3(
            -0.62 + Float(gy) * 0.42,
            0.55 + Float(gx) * 0.58,
            0
        )
        rimLightNode.eulerAngles = SCNVector3(
            0.45 - Float(gy) * 0.30,
            -2.35 - Float(gx) * 0.48,
            0
        )

        // Inertial 360° finger spin decay + serene idle levitation + subtle gyro spatial parallax
        if !isDragging {
            let speed = simd_length(angularVelocity)
            if speed > 0.04 {
                let yaw = simd_quatf(angle: angularVelocity.x * dt, axis: SIMD3(0, 1, 0))
                let pitch = simd_quatf(angle: angularVelocity.y * dt, axis: SIMD3(1, 0, 0))
                userOrientation = simd_normalize(pitch * yaw * userOrientation)
                let decay = pow(0.14, dt) // silky natural damping
                angularVelocity *= decay
            } else {
                angularVelocity = .zero
                // Slow organic continuous gentle crystal sway around current orientation or slow return toward ideal display angle
                let swayYaw = simd_quatf(angle: sin(idleTime * 0.65) * 0.22 + gyro.x * 0.24, axis: SIMD3(0, 1, 0))
                let swayPitch = simd_quatf(angle: cos(idleTime * 0.48) * 0.09 - gyro.y * 0.20, axis: SIMD3(1, 0, 0))
                let target = simd_normalize(swayPitch * swayYaw * restOrientation)
                userOrientation = simd_slerp(userOrientation, target, min(1.0, dt * 0.95))
            }
            pivotNode.simdOrientation = userOrientation
        }

        // Gentle zero-gravity levitation bob
        pivotNode.position.y = sin(idleTime * 1.45) * 0.055

        // Living internal core pulse
        let corePulse = 1.0 + sin(idleTime * (1.8 + currentProfile.steamStrength * 2.6)) * (0.018 + currentProfile.steamStrength * 0.025)
        innerNode.scale = SCNVector3(corePulse, corePulse, corePulse)

        // Live 3D internal air bubble buoyancy
        let bSpeed = currentProfile.bubbleSpeed
        for b in bubbleSeeds {
            let rise = sin(idleTime * bSpeed + b.phase) * (0.04 + currentProfile.steamStrength * 0.09)
            let drift = cos(idleTime * bSpeed * 0.7 + b.phase) * 0.025
            b.node.position = SCNVector3(b.basePos.x + drift, b.basePos.y + rise, b.basePos.z)
        }

        // Live boiling vapor ribbon sway
        if !steamGroup.isHidden {
            for s in steamNodes {
                s.node.eulerAngles.y = sin(idleTime * 2.1 + s.phase) * 0.35
                s.node.position.y = 0.80 + sin(idleTime * 2.8 + s.phase) * 0.045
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
        let key = "crystal-\(bucket)-\(pixelSize)" as NSString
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
