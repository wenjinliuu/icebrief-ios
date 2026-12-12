import SwiftUI

/// 雾彩 14 色与纯白冰霜画布体系（对齐 ima-research-options / shared/palette.js）
public enum IcePalette {
    public static let sky = Color(red: 22 / 255, green: 150 / 255, blue: 240 / 255)        // #1696F0
    public static let aqua = Color(red: 14 / 255, green: 192 / 255, blue: 180 / 255)       // #0EC0B4
    public static let sage = Color(red: 25 / 255, green: 153 / 255, blue: 109 / 255)       // #19996D
    public static let amber = Color(red: 204 / 255, green: 122 / 255, blue: 24 / 255)      // #CC7A18
    public static let coral = Color(red: 220 / 255, green: 74 / 255, blue: 74 / 255)       // #DC4A4A
    public static let indigo = Color(red: 46 / 255, green: 98 / 255, blue: 212 / 255)      // #2E62D4
    public static let frostTop = Color(red: 246 / 255, green: 250 / 255, blue: 255 / 255)  // #F6FAFF
    public static let frostBottom = Color(red: 238 / 255, green: 245 / 255, blue: 252 / 255) // #EEF5FC
}

public struct IceGlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat

    public func body(content: Content) -> some View {
        content
            .padding(16)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.85), lineWidth: 1)
            )
            .shadow(color: IcePalette.sky.opacity(0.08), radius: 14, x: 0, y: 6)
    }
}

public extension View {
    func iceGlassCard(cornerRadius: CGFloat = 22) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius))
    }
}
