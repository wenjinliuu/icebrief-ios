import Photos
import SwiftUI
import UIKit

/// Gen-Z Collectible Optical Acrylic "今日冰签" Shareable Card Sheet
/// Renders an ultra-clean translucent crystal keepsake card with live 3D optical ice core,
/// composite temperature, thermal spectrum rail, top ice-crack insight, and AI 8-layer thermal barcode,
/// exportable at 2× Retina PNG via `ImageRenderer`.
struct IceCardShareSheet: View {
    let snapshot: IceIndexSnapshot
    let cryoMetrics: CryoMetricsDTO?
    let cracks: [IceCrackDTO]
    let aiLayers: [ExploreLayerDTO]
    let dateLabel: String

    @Environment(\.dismiss) private var dismiss
    @State private var toastMessage: String?
    @State private var shareFileURL: URL?
    @State private var showShareSheet = false
    @State private var isExporting = false

    private var bandHue: IceHue {
        IcePalette.hue(forBand: snapshot.band)
    }

    private var insightLine: String {
        if let topCrack = cracks.first {
            let delta = String(format: "%.1f°", topCrack.deltaTemperature)
            let titleAlreadyCompares = topCrack.title.localizedCaseInsensitiveContains("vs")
                || (!topCrack.hotLabel.isEmpty && topCrack.title.contains(topCrack.hotLabel))
            if titleAlreadyCompares || topCrack.hotLabel.isEmpty || topCrack.coldLabel.isEmpty {
                return "\(topCrack.title)（温差 \(delta)）"
            }
            return "\(topCrack.title) \(delta) · \(topCrack.hotLabel) vs \(topCrack.coldLabel)"
        }
        if let summary = cryoMetrics?.surfaceSummary, !summary.isEmpty {
            return summary
        }
        return snapshot.band.plainSummary
    }

    private var signatureData: (temps: [Double], label: String) {
        let weighted = aiLayers.filter(\.weighted).sorted { ($0.weight ?? 0) > ($1.weight ?? 0) }
        if !weighted.isEmpty {
            return (weighted.prefix(8).map { $0.hasReading ? $0.temperature : 0 }, "AI 8-LAYER SPECTRUM")
        }
        return (snapshot.facets.map(\.temperature), "6D CRYSTAL SPECTRUM")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Soft pastel optical wash behind floating acrylic card
                LinearGradient(
                    stops: [
                        .init(color: bandHue.mistStart, location: 0.0),
                        .init(color: bandHue.mistMid, location: 0.48),
                        .init(color: Color.white, location: 1.0),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        IceAcrylicCardCanvas(
                            snapshot: snapshot,
                            cryoMetrics: cryoMetrics,
                            insightLine: insightLine,
                            signatureTemps: signatureData.temps,
                            signatureLabel: signatureData.label,
                            dateLabel: dateLabel
                        )
                        .padding(.horizontal, 20)
                        .padding(.top, 12)

                        // Native iOS 26 Liquid Glass Export Actions
                        HStack(spacing: 10) {
                            Button {
                                saveToPhotos()
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.down.to.line")
                                        .font(.footnote.weight(.bold))
                                    Text(isExporting ? "导出中…" : "保存 2× 高清冰签")
                                        .font(.subheadline.weight(.bold))
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(IcePalette.primaryPillGradient, in: Capsule(style: .continuous))
                                .shadow(color: IceHue.sky.mark.opacity(0.28), radius: 10, x: 0, y: 4)
                            }
                            .iceCrystallinePress()
                            .disabled(isExporting)

                            Button {
                                prepareShare()
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.footnote.weight(.bold))
                                    Text("分享")
                                        .font(.subheadline.weight(.bold))
                                }
                                .foregroundStyle(IcePalette.ink)
                                .padding(.horizontal, 22)
                                .frame(minHeight: 48)
                                .glassEffect(.regular.interactive(), in: .capsule)
                            }
                            .buttonStyle(.plain)
                            .disabled(isExporting)
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("今日冰签")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("ice_card_share_done")
                }
            }
            .overlay(alignment: .top) {
                if let toastMessage {
                    Text(toastMessage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(IcePalette.ink.opacity(0.92), in: Capsule(style: .continuous))
                        .padding(.top, 10)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let shareFileURL {
                    IceCardActivitySheet(items: [shareFileURL])
                }
            }
            .accessibilityIdentifier("ice_card_share_sheet")
        }
    }

    @MainActor
    private func renderExportImage() -> UIImage? {
        let exportView = ZStack {
            LinearGradient(
                stops: [
                    .init(color: bandHue.mistStart, location: 0.0),
                    .init(color: bandHue.mistMid, location: 0.55),
                    .init(color: Color.white, location: 1.0),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            IceAcrylicCardCanvas(
                snapshot: snapshot,
                cryoMetrics: cryoMetrics,
                insightLine: insightLine,
                signatureTemps: signatureData.temps,
                signatureLabel: signatureData.label,
                dateLabel: dateLabel
            )
            .padding(28)
        }
        .frame(width: 420)
        let renderer = ImageRenderer(content: exportView)
        renderer.scale = 2.0
        return renderer.uiImage
    }

    @MainActor
    private func saveToPhotos() {
        isExporting = true
        guard let img = renderExportImage() else {
            isExporting = false
            showToast("冰签渲染失败，请重试")
            return
        }
        Task {
            defer { isExporting = false }
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                showToast("请在系统设置中允许保存图片到相册")
                return
            }
            do {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    PHPhotoLibrary.shared().performChanges({
                        PHAssetChangeRequest.creationRequestForAsset(from: img)
                    }) { ok, error in
                        if ok {
                            continuation.resume()
                        } else {
                            continuation.resume(throwing: error ?? NSError(domain: "IceCardShare", code: -1))
                        }
                    }
                }
                showToast("已保存 2× 高清今日冰签至相册")
            } catch {
                showToast("保存失败，请改用系统分享")
            }
        }
    }

    @MainActor
    private func prepareShare() {
        isExporting = true
        defer { isExporting = false }
        guard let img = renderExportImage(), let png = img.pngData() else {
            showToast("冰签生成失败，请重试")
            return
        }
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("IceBrief-IceCard-\(dateLabel.replacingOccurrences(of: "/", with: "-")).png")
        do {
            try png.write(to: tempURL, options: .atomic)
            shareFileURL = tempURL
            showShareSheet = true
        } catch {
            showToast("导出临时文件失败")
        }
    }

    private func showToast(_ text: String) {
        withAnimation(IceSpring.crisp) {
            toastMessage = text
        }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            await MainActor.run {
                withAnimation(IceSpring.crisp) {
                    if toastMessage == text { toastMessage = nil }
                }
            }
        }
    }
}

/// Pure SwiftUI acrylic keepsake card rendered both live in the sheet and offscreen by `ImageRenderer`.
struct IceAcrylicCardCanvas: View {
    let snapshot: IceIndexSnapshot
    let cryoMetrics: CryoMetricsDTO?
    let insightLine: String
    let signatureTemps: [Double]
    var signatureLabel: String = "6D CRYSTAL SPECTRUM"
    let dateLabel: String

    private var bandHue: IceHue {
        IcePalette.hue(forBand: snapshot.band)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        VStack(spacing: 14) {
            // Top editorial masthead
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(bandHue.iconGradient)
                        .frame(width: 8, height: 8)
                    Text("ICEBRIEF · 冰块简报")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                Text(dateLabel)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            // Centerpiece 3D Optical Crystal Cube
            LivingIceCoreView(band: snapshot.band, size: 176, animated: false)
                .padding(.vertical, -4)

            // Oversized sharp geometric composite temperature
            VStack(spacing: 7) {
                Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                    .font(.system(size: 56, weight: .heavy))
                    .tracking(-2.2)
                    .monospacedDigit()
                    .foregroundStyle(bandHue.ink)

                HStack(spacing: 7) {
                    HStack(spacing: 5) {
                        Circle().fill(bandHue.iconGradient).frame(width: 7, height: 7)
                        Text(snapshot.band.rawValue)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(bandHue.ink)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(bandHue.pillFill, in: Capsule(style: .continuous))
                    .overlay(Capsule().strokeBorder(bandHue.pillBorder, lineWidth: 0.8))

                    Text("90D P\(snapshot.percentile90d)")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(IcePalette.subSurface, in: Capsule(style: .continuous))
                }
            }

            // Precision thermal spectrum rail
            VStack(spacing: 3) {
                IceThermalTrackView(
                    progress: IceThermalScale.progress(snapshot.compositeTemperature),
                    thumbColor: bandHue.mark
                )
                HStack {
                    Text(verbatim: "−50°")
                    Spacer()
                    Text("0° 冰点").fontWeight(.semibold)
                    Spacer()
                    Text(verbatim: "+50°")
                }
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundStyle(IcePalette.inkTertiary)
            }

            // Telemetry trio
            if let m = cryoMetrics {
                HStack(spacing: 0) {
                    miniStat("单日温变", IceFormat.deltaTemperature(m.meltRate1d))
                    miniStat("冰层厚度", "\(m.iceDepth)")
                    miniStat("大盘冰裂", String(format: "%.1f°", m.crackIndex))
                }
                .padding(.vertical, 8)
                .background(IcePalette.subSurface.opacity(0.82), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }

            // One-line structural insight
            Text(insightLine)
                .font(.footnote.weight(.medium))
                .foregroundStyle(IcePalette.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .lineLimit(2)
                .padding(.horizontal, 4)

            // AI 8-Layer Thermal Color Signature Barcode
            if !signatureTemps.isEmpty {
                VStack(spacing: 5) {
                    HStack(spacing: 4) {
                        ForEach(Array(signatureTemps.enumerated()), id: \.offset) { _, temp in
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(HeatScale.gradient(temp))
                                .frame(height: 14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.7), lineWidth: 0.7)
                                )
                        }
                    }
                    HStack {
                        Text(signatureLabel)
                        Spacer()
                        Text("COOL CLARITY")
                    }
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(IcePalette.inkTertiary)
                }
            }

            Text(AppConfig.complianceDisclaimer)
                .font(.system(size: 9))
                .foregroundStyle(IcePalette.inkTertiary.opacity(0.85))
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .background(
            shape
                .fill(Color.white)
                .shadow(color: bandHue.mark.opacity(0.14), radius: 22, x: 0, y: 10)
                .shadow(color: IcePalette.cardShadow, radius: 6, x: 0, y: 2)
        )
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: [Color.white, bandHue.cardBorder.opacity(0.85)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.3
            )
        )
    }

    private func miniStat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                .foregroundStyle(IcePalette.ink)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct IceCardActivitySheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
