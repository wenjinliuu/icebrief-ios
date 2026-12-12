import SwiftUI
import UIKit

struct DigestReaderView: View {
    let slug: String
    @Bindable var store: AppStore

    @State private var detail: DigestDetailResponseDTO?
    @State private var loadState: LoadState = .idle
    @State private var activeSafariURL: IdentifiableURL?
    @State private var isExporting = false
    @State private var toastMessage: String?
    @State private var shareItem: ShareablePosterFile?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if loadState.isLoading && detail == nil {
                    ProgressView("正在加载冰析全文…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                } else if let err = loadState.errorMessage, detail == nil {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("无法读取冰析文章")
                            .font(.headline)
                            .foregroundStyle(IcePalette.coral)
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                        Button("重试") {
                            Task { await load(forceRefresh: true) }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(IcePalette.sky)
                    }
                    .padding(.vertical, 24)
                } else if let detail {
                    editorialContent(detail)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 32)
        }
        .background(IcePalette.editorialWhite.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom) {
            if let detail {
                floatingActionIsland(detail)
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                Text(toastMessage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(IcePalette.ink.opacity(0.92), in: Capsule(style: .continuous))
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .task(id: slug) {
            await load(forceRefresh: false)
        }
        .sheet(item: $activeSafariURL) { item in
            SafariSheetView(url: item.url)
                .ignoresSafeArea()
        }
        .sheet(item: $shareItem) { file in
            ActivityShareSheet(items: [file.url])
        }
        .accessibilityIdentifier("digest_reader_view")
    }

    private func load(forceRefresh: Bool) async {
        if detail == nil { loadState = .loading }
        do {
            let res = try await store.api.fetchDigestDetail(slug: slug, forceRefresh: forceRefresh)
            detail = res.value
            loadState = .loaded(isStale: res.isStale)
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }

    @ViewBuilder
    private func editorialContent(_ detail: DigestDetailResponseDTO) -> some View {
        // 顶部刊物元信息
        HStack(spacing: 8) {
            Text("\(detail.categoryLabel) · \(detail.date)")
                .font(.caption.weight(.bold))
                .foregroundStyle(IcePalette.sky)
            Spacer()
            IcePillBadge("仅展示公开授权内容", color: IcePalette.sage)
        }

        // 纯白开放刊物大标题与导语
        VStack(alignment: .leading, spacing: 10) {
            Text(detail.title)
                .font(.title2.weight(.heavy))
                .foregroundStyle(IcePalette.ink)
                .fixedSize(horizontal: false, vertical: true)

            if !detail.summary.isEmpty {
                Text(detail.summary)
                    .font(.subheadline)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(4)
            }
        }

        // 关键数字卡片（若有）
        if !detail.hero.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(detail.hero)
                    .font(.title2.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.toneColor(detail.heroTone))
                if !detail.heroLabel.isEmpty {
                    Text(detail.heroLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                Spacer()
            }
            .padding(14)
            .background(IcePalette.frostTop, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(IcePalette.hairline, lineWidth: 1))
        }

        // 原生矢量逻辑架构图
        if let diagram = detail.diagram, !diagram.nodes.isEmpty {
            DigestVectorDiagramView(diagram: diagram, compact: true) { sym in
                store.openStock(sym)
            }
        }

        // 编号要点
        if !detail.points.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(detail.points.enumerated()), id: \.offset) { idx, point in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(idx + 1)")
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(IcePalette.sky, in: Circle())
                        Text(point)
                            .font(.subheadline)
                            .foregroundStyle(IcePalette.ink)
                            .lineSpacing(4)
                    }
                }
            }
        }

        // 结构化章节正文
        if !detail.sections.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(detail.sections) { sec in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(sec.title)
                            .font(.headline)
                            .foregroundStyle(IcePalette.ink)
                        Text(sec.body)
                            .font(.body)
                            .foregroundStyle(IcePalette.ink.opacity(0.9))
                            .lineSpacing(5)
                    }
                }
            }
        }

        // 可点击关联标的胶囊
        if !detail.tickers.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("关联标的")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.inkSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(detail.tickers, id: \.self) { sym in
                            Button {
                                store.openStock(sym)
                            } label: {
                                IcePillBadge(sym, color: IcePalette.sky)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }

        // 合规口径、来源外链与海报版本卡
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("合规口径与海报版本")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                IcePillBadge("2× PNG · 2160px", color: IcePalette.sky)
            }

            if !detail.sources.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(detail.sources) { src in
                        if let raw = src.url, let u = URL(string: raw) {
                            Button {
                                activeSafariURL = IdentifiableURL(u)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "link")
                                        .font(.caption2)
                                    Text(src.label)
                                        .font(.caption.weight(.semibold))
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 9, weight: .bold))
                                }
                                .foregroundStyle(IcePalette.sky)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Text("· \(src.label)")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                }
            }

            Text(detail.disclaimer)
                .font(.caption2)
                .foregroundStyle(IcePalette.inkSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IcePalette.frostTop, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(IcePalette.hairline, lineWidth: 1))
    }

    // MARK: - Floating Bottom Action Island

    private func floatingActionIsland(_ detail: DigestDetailResponseDTO) -> some View {
        HStack(spacing: 10) {
            Button {
                savePoster(detail)
            } label: {
                HStack(spacing: 8) {
                    if isExporting {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.down.to.line")
                            .font(.subheadline.weight(.bold))
                    }
                    Text(isExporting ? "正在渲染 2× 长图…" : "保存 2× 高清海报长图")
                        .font(.subheadline.weight(.bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    LinearGradient(
                        colors: [IcePalette.sky, IcePalette.aqua],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: Capsule(style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .disabled(isExporting)

            Button {
                prepareShare(detail)
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(IcePalette.ink)
                    .frame(width: 44, height: 44)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(IcePalette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("分享 2× 海报")

            Button {
                store.toggleBookmark(detail.slug)
                showToast(store.isBookmarked(detail.slug) ? "已收藏到自选" : "已取消收藏")
            } label: {
                Image(systemName: store.isBookmarked(detail.slug) ? "bookmark.fill" : "bookmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(store.isBookmarked(detail.slug) ? IcePalette.sky : IcePalette.ink)
                    .frame(width: 44, height: 44)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(IcePalette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("收藏文章")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private func savePoster(_ detail: DigestDetailResponseDTO) {
        isExporting = true
        Task {
            do {
                let px = try await DigestPosterRenderer.saveToPhotoLibrary(detail: detail)
                showToast("已保存 \(Int(px.width))×\(Int(px.height)) 高清长图到相册")
            } catch {
                showToast(error.localizedDescription)
            }
            isExporting = false
        }
    }

    private func prepareShare(_ detail: DigestDetailResponseDTO) {
        guard let png = DigestPosterRenderer.renderPNGData(for: detail, scale: 2.0) else {
            showToast("海报生成失败")
            return
        }
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("IceBrief-\(detail.slug)-2x.png")
        do {
            try png.write(to: tempURL, options: .atomic)
            shareItem = ShareablePosterFile(url: tempURL)
        } catch {
            showToast("分享文件写入失败")
        }
    }

    private func showToast(_ text: String) {
        withAnimation {
            toastMessage = text
        }
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            await MainActor.run {
                if toastMessage == text {
                    withAnimation { toastMessage = nil }
                }
            }
        }
    }
}

private struct ShareablePosterFile: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
