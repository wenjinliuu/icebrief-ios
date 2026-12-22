import Photos
import SwiftUI
import UIKit

/// 纯白开放刊物 2× 高清长图导出画布（1080pt 逻辑宽 × scale 2.0 = 2160px 宽 PNG）
public struct DigestPosterCanvasView: View {
    public let detail: DigestDetailResponseDTO

    public init(detail: DigestDetailResponseDTO) {
        self.detail = detail
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            // 顶部刊头
            HStack {
                HStack(spacing: 10) {
                    Image(systemName: "cube.transparent.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(IcePalette.sky)
                    Text("冰块简报 · 冰析")
                        .font(.system(size: 24, weight: .heavy))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                Text("\(detail.categoryLabel) · \(detail.date)")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(IcePalette.sky)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(IcePalette.sky.opacity(0.11), in: Capsule(style: .continuous))
            }

            Rectangle()
                .fill(IcePalette.hairline)
                .frame(height: 1.5)

            // 标题与导语
            VStack(alignment: .leading, spacing: 14) {
                Text(detail.title)
                    .font(.system(size: 42, weight: .heavy))
                    .foregroundStyle(IcePalette.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if !detail.summary.isEmpty {
                    Text(detail.summary)
                        .font(.system(size: 24, weight: .regular))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !detail.hero.isEmpty {
                HStack(spacing: 14) {
                    Text(detail.hero)
                        .font(.system(size: 38, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.toneColor(detail.heroTone))
                    if !detail.heroLabel.isEmpty {
                        Text(detail.heroLabel)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    Spacer()
                }
                .padding(22)
                .background(IcePalette.frostTop, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(IcePalette.hairline, lineWidth: 1.5)
                )
            }

            // 原生矢量逻辑架构图
            if let diagram = detail.diagram, !diagram.nodes.isEmpty {
                DigestVectorDiagramView(diagram: diagram, compact: false)
            }

            // 核心要点
            if !detail.points.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(detail.points.enumerated()), id: \.offset) { idx, point in
                        HStack(alignment: .top, spacing: 14) {
                            Text("\(idx + 1)")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(IcePalette.sky, in: Circle())
                            Text(point)
                                .font(.system(size: 24, weight: .medium))
                                .foregroundStyle(IcePalette.ink)
                                .lineSpacing(5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            // 结构化正文节
            if !detail.sections.isEmpty {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(detail.sections) { sec in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(sec.title)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(IcePalette.ink)
                            Text(sec.body)
                                .font(.system(size: 22))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(6)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            // 关联标的胶囊
            if !detail.tickers.isEmpty {
                HStack(spacing: 10) {
                    Text("关联标的")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                    ForEach(detail.tickers.prefix(6), id: \.self) { sym in
                        Text(sym)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(IcePalette.sky)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(IcePalette.sky.opacity(0.11), in: Capsule(style: .continuous))
                    }
                    Spacer()
                }
            }

            // 合规出处与免责声明页脚
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("数据与出处")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(IcePalette.ink)
                    Spacer()
                    Text("IceBrief · 2× PNG 2160px")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(IcePalette.sky)
                }
                if !detail.sources.isEmpty {
                    Text("参考来源：\(detail.sources.map(\.label).joined(separator: " × "))")
                        .font(.system(size: 19))
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                Text(detail.disclaimer)
                    .font(.system(size: 18))
                    .foregroundStyle(IcePalette.inkSecondary)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(IcePalette.frostTop, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(IcePalette.hairline, lineWidth: 1)
            )
        }
        .padding(44)
        .frame(width: 1080, alignment: .leading)
        .background(Color.white)
    }
}

/// 纯矢量逻辑架构图渲染器（核心实线彩边 + 外围灰底虚线边，对齐雾彩 14 色刊物规范）
public struct DigestVectorDiagramView: View {
    public let diagram: DigestDiagramDTO
    public var compact: Bool = true
    public var onTapTicker: ((String) -> Void)?

    public init(diagram: DigestDiagramDTO, compact: Bool = true, onTapTicker: ((String) -> Void)? = nil) {
        self.diagram = diagram
        self.compact = compact
        self.onTapTicker = onTapTicker
    }

    private var coreNodes: [DigestDiagramNodeDTO] {
        let filtered = diagram.nodes.filter { ($0.role ?? "core") != "peripheral" }
        return filtered.isEmpty ? diagram.nodes : filtered
    }

    private var peripheralNodes: [DigestDiagramNodeDTO] {
        diagram.nodes.filter { $0.role == "peripheral" }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 18) {
            VStack(alignment: .leading, spacing: compact ? 3 : 6) {
                Text(diagram.title)
                    .font(compact ? .caption.weight(.bold) : .system(size: 24, weight: .bold))
                    .foregroundStyle(IcePalette.sky)
                    .fixedSize(horizontal: false, vertical: true)
                Text(diagram.subtitle ?? "冰块原创矢量重绘")
                    .font(compact ? .caption2 : .system(size: 18))
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(compact ? 1 : 2)
            }

            // 核心链路（实线彩边 + 方向箭头）
            HStack(spacing: compact ? 6 : 12) {
                ForEach(Array(coreNodes.prefix(4).enumerated()), id: \.element.id) { idx, node in
                    let accent = nodeAccent(node.tone)
                    nodeCard(node: node, accent: accent, dashed: false)

                    if idx < min(coreNodes.count, 4) - 1 {
                        Image(systemName: "arrow.right")
                            .font(compact ? .caption2.weight(.bold) : .system(size: 20, weight: .bold))
                            .foregroundStyle(IcePalette.sky.opacity(0.75))
                    }
                }
            }

            // 边标签汇总
            if let edges = diagram.edges, !edges.isEmpty {
                let labels = edges.compactMap(\.label).filter { !$0.isEmpty }
                if !labels.isEmpty {
                    Text(labels.joined(separator: "  ·  "))
                        .font(compact ? .caption2 : .system(size: 18))
                        .foregroundStyle(IcePalette.inkSecondary)
                }
            }

            // 外围受影响节点（灰底/雾红虚线边）
            if !peripheralNodes.isEmpty {
                VStack(spacing: compact ? 6 : 10) {
                    ForEach(peripheralNodes) { node in
                        let accent = node.tone == "bear" || node.tone == "down" ? IcePalette.coral : IcePalette.inkSecondary
                        nodeCard(node: node, accent: accent, dashed: true)
                    }
                }
            }

            if let footnote = diagram.footnote, !footnote.isEmpty {
                Text(footnote)
                    .font(compact ? .system(size: 10) : .system(size: 17))
                    .foregroundStyle(IcePalette.inkSecondary)
            }
        }
        .padding(compact ? 14 : 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IceHue.sky.mistGradient, in: RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous)
                .strokeBorder(IceHue.sky.cardBorder, lineWidth: 0.9)
        )
    }

    @ViewBuilder
    private func nodeCard(node: DigestDiagramNodeDTO, accent: Color, dashed: Bool) -> some View {
        let content = VStack(alignment: dashed ? .leading : .center, spacing: compact ? 3 : 6) {
            if let ticker = node.ticker, !ticker.isEmpty {
                Text(ticker)
                    .font(compact ? .system(size: 10, weight: .heavy, design: .rounded) : .system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(accent)
            }
            Text(node.title)
                .font(compact ? .caption2.weight(.bold) : .system(size: 20, weight: .bold))
                .foregroundStyle(IcePalette.ink)
                .multilineTextAlignment(dashed ? .leading : .center)
                .lineLimit(2)
            if let sub = node.subtitle, !sub.isEmpty {
                Text(sub)
                    .font(compact ? .system(size: 10) : .system(size: 17))
                    .foregroundStyle(IcePalette.inkSecondary)
                    .multilineTextAlignment(dashed ? .leading : .center)
                    .lineLimit(2)
            }
        }
        .padding(compact ? 9 : 16)
        .frame(maxWidth: .infinity, alignment: dashed ? .leading : .center)
        .background(
            RoundedRectangle(cornerRadius: compact ? 12 : 14, style: .continuous)
                .fill(dashed ? accent.opacity(0.06) : Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 12 : 14, style: .continuous)
                .strokeBorder(
                    accent.opacity(dashed ? 0.42 : 0.45),
                    style: dashed ? StrokeStyle(lineWidth: 1.1, dash: [5, 3]) : StrokeStyle(lineWidth: 1.1)
                )
        )

        if let ticker = node.ticker, !ticker.isEmpty, let onTapTicker {
            Button {
                onTapTicker(ticker)
            } label: {
                content
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }

    private func nodeAccent(_ tone: String?) -> Color {
        switch (tone ?? "").lowercased() {
        case "bull", "up": return IcePalette.sage
        case "bear", "down": return IcePalette.coral
        case "amber", "warn": return IcePalette.amber
        case "aqua": return IcePalette.aqua
        case "indigo": return IcePalette.indigo
        default: return IcePalette.sky
        }
    }
}

public enum DigestExportError: Error, LocalizedError {
    case renderFailed
    case photoPermissionDenied
    case saveFailed(String)

    public var errorDescription: String? {
        switch self {
        case .renderFailed: return "海报长图渲染失败"
        case .photoPermissionDenied: return "未授予相册写入权限，请在系统设置中允许保存图片"
        case .saveFailed(let msg): return "保存到相册失败：\(msg)"
        }
    }
}

public enum DigestPosterRenderer {
    /// 以 2× 渲染纯白刊物长图（默认 1080pt × 2.0 = 2160px 宽 PNG）
    @MainActor
    public static func renderImage(for detail: DigestDetailResponseDTO, scale: CGFloat = 2.0) -> UIImage? {
        let renderer = ImageRenderer(content: DigestPosterCanvasView(detail: detail))
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(width: 1080, height: nil)
        return renderer.uiImage
    }

    @MainActor
    public static func renderPNGData(for detail: DigestDetailResponseDTO, scale: CGFloat = 2.0) -> Data? {
        renderImage(for: detail, scale: scale)?.pngData()
    }

    @MainActor
    public static func saveToPhotoLibrary(detail: DigestDetailResponseDTO) async throws -> CGSize {
        guard let image = renderImage(for: detail, scale: 2.0) else {
            throw DigestExportError.renderFailed
        }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw DigestExportError.photoPermissionDenied
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }) { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: DigestExportError.saveFailed(error?.localizedDescription ?? "未知错误"))
                }
            }
        }
        return CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    }
}
