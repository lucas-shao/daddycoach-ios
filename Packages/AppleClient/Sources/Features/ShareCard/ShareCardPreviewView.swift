import Algorithms
import Domain
import SwiftUI
import UIKit

struct ShareCardPreviewView: View {
    @Bindable var session: AppSession
    @State private var pngData: Data?
    @State private var previewImage: UIImage?
    @State private var renderFailed = false
    @State private var isRendering = true
    @State private var busyAction: String?
    @State private var toast: String?
    @State private var copyFailed = false
    @State private var saveDenied = false
    @State private var saveFailed = false
    @State private var showShare = false
    @State private var shareAnchor = CGRect.zero

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let available = CGSize(
                width: proxy.size.width - max(safe.leading, 16) - max(safe.trailing, 16),
                height: proxy.size.height - max(safe.top, 16) - max(safe.bottom, 16)
            )
            let windowSize = previewWindowSize(fallback: proxy.size)
            let measured = CGSize(
                width: min(available.width, windowSize.width - max(safe.leading, 16) - max(safe.trailing, 16)),
                height: min(available.height, windowSize.height - max(safe.top, 16) - max(safe.bottom, 16))
            )
            let landscape = ShareCardPolicy.previewUsesSideBySide(
                availableWidth: measured.width,
                availableHeight: measured.height
            )
            ZStack {
                DesignTokens.ColorToken.scrim.opacity(0.4).ignoresSafeArea()
                    .background(.ultraThinMaterial)
                modal(landscape: landscape, available: available)
                if let toast {
                    toastView(toast, width: min(360, available.width))
                }
            }
        }
        .preferredColorScheme(nil)
        .task { await renderIfNeeded() }
        .sheet(isPresented: $showShare) {
            if let pngData {
                ShareSheetView(data: pngData) { success in
                    busyAction = nil
                    if !success {
                        toast = ShareCardPolicy.shareFailureToast
                    }
                }
            }
        }
        .alert("暂时不能存到相册", isPresented: $saveDenied) {
            Button("去设置") { openSettings() }
            Button("复制图片") { Task { await copyImage() } }
            Button("取消", role: .cancel) {}
        } message: {
            Text(ShareCardPolicy.saveDeniedHint)
        }
        .alert("图片没复制成功", isPresented: $copyFailed) {
            Button("重试") { Task { await copyImage() } }
            Button("存到相册") { Task { await saveImage() } }
            Button("取消", role: .cancel) {}
        } message: {
            Text(ShareCardPolicy.copyFailureToast)
        }
        .alert("图片没保存成功", isPresented: $saveFailed) {
            Button("重试") { Task { await saveImage() } }
            Button("复制图片") { Task { await copyImage() } }
            Button("取消", role: .cancel) {}
        } message: {
            Text(ShareCardPolicy.saveFailureToast)
        }
        .onDisappear {
            pngData = nil
            previewImage = nil
        }
    }

    private func modal(landscape: Bool, available: CGSize) -> some View {
        let width = min(landscape ? 888 : 504, available.width)
        let height = min(landscape ? 600 : 840, available.height)
        return VStack(spacing: 0) {
            header
            if landscape {
                HStack(alignment: .center, spacing: 24) {
                    previewPane(maxWidth: 360)
                    actionPane(width: min(408, width - 420))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        previewPane(maxWidth: min(360, width - 32))
                        actionPane(width: min(432, width - 32))
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .frame(width: width, height: height)
        .background(DesignTokens.ColorToken.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: DesignTokens.ColorToken.modalShadow.opacity(0.22), radius: 80, y: 25)
        .accessibilityElement(children: .contain)
    }

    private var header: some View {
        HStack {
            Text("我的打卡图")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(DesignTokens.ColorToken.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                session.dismissShareCard()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                    .frame(width: 48, height: 48)
                    .background(DesignTokens.ColorToken.control)
                    .clipShape(Circle())
            }
            .accessibilityLabel("关闭")
            .accessibilityIdentifier("shareCard.close")
        }
        .padding(.horizontal, 24)
        .frame(height: 84)
    }

    @ViewBuilder
    private func previewPane(maxWidth: CGFloat) -> some View {
        VStack(spacing: 8) {
            if isRendering {
                ProgressView(ShareCardPolicy.renderingCopy)
                    .frame(width: maxWidth, height: maxWidth * 4 / 3)
            } else if renderFailed {
                VStack(spacing: 12) {
                    Text(ShareCardPolicy.renderFailureCopy)
                        .multilineTextAlignment(.center)
                    Button("重新生成") { Task { await render(force: true) } }
                        .frame(minHeight: 48)
                }
                .frame(width: maxWidth, height: maxWidth * 4 / 3)
            } else if let previewImage {
                Image(uiImage: previewImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: maxWidth)
                    .accessibilityLabel(session.shareCardPresentation?.model.accessibilitySummary ?? "打卡图预览")
            }
        }
    }

    private func actionPane(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ShareCardPolicy.previewHint)
                .font(.system(size: 18))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
                .fixedSize(horizontal: false, vertical: true)
            exportButton(
                title: busyAction == "copy" ? "复制中…" : "复制图片",
                icon: "doc.on.doc",
                height: 60,
                fill: DesignTokens.ColorToken.mustBlue,
                foreground: .white,
                identifier: "shareCard.copy"
            ) {
                Task { await copyImage() }
            }
            exportButton(
                title: busyAction == "save" ? "保存中…" : "存到相册",
                icon: "square.and.arrow.down",
                height: 52,
                fill: DesignTokens.ColorToken.mustFill,
                foreground: DesignTokens.ColorToken.mustBlue,
                identifier: "shareCard.save"
            ) {
                Task { await saveImage() }
            }
            exportButton(
                title: busyAction == "share" ? "正在打开…" : "分享给微信/更多",
                icon: "square.and.arrow.up",
                height: 52,
                fill: DesignTokens.ColorToken.surface,
                foreground: DesignTokens.ColorToken.ink,
                stroke: true,
                identifier: "shareCard.share"
            ) {
                busyAction = "share"
                showShare = true
            }
            Text(ShareCardPolicy.wechatPasteHint)
                .font(.system(size: 14))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
        }
        .frame(width: width, alignment: .top)
        .disabled(pngData == nil || busyAction != nil)
        .opacity(pngData == nil ? 0.45 : 1)
    }

    private func exportButton(
        title: String,
        icon: String,
        height: CGFloat,
        fill: Color,
        foreground: Color,
        stroke: Bool = false,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                Text(title)
                    .font(.system(size: height >= 60 ? 21 : 19, weight: .bold))
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(minHeight: height)
            .background(fill)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(stroke ? DesignTokens.ColorToken.stroke : .clear, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
    }

    private func toastView(_ text: String, width: CGFloat) -> some View {
        VStack {
            Spacer()
            Text(text)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .frame(width: width, height: 56)
                .background(DesignTokens.ColorToken.ink.opacity(0.92))
                .clipShape(Capsule())
                .padding(.bottom, 28)
                .accessibilityAddTraits(.updatesFrequently)
        }
        .allowsHitTesting(false)
    }

    private func renderIfNeeded() async {
        if pngData != nil { return }
        await render(force: false)
    }

    private func render(force: Bool) async {
        if !force, pngData != nil { return }
        isRendering = true
        renderFailed = false
        guard let model = session.shareCardPresentation?.model else {
            isRendering = false
            renderFailed = true
            return
        }
        let data = ShareCardRenderer.pngData(for: model)
        pngData = data
        previewImage = data.flatMap(ShareCardRenderer.previewImage(from:))
        renderFailed = data == nil
        isRendering = false
    }

    private func copyImage() async {
        guard let pngData else { return }
        busyAction = "copy"
        let ok = ShareCardExportService.copyPNG(pngData)
        await MainActor.run {
            busyAction = nil
            if ok {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                announce(ShareCardPolicy.copySuccessToast)
            } else {
                copyFailed = true
            }
        }
    }

    private func saveImage() async {
        guard let pngData else { return }
        busyAction = "save"
        var status = ShareCardExportService.photoAddStatus()
        if status == .notDetermined {
            status = await ShareCardExportService.requestAddAccess()
        }
        if status == .denied || status == .restricted {
            busyAction = nil
            saveDenied = true
            return
        }
        let ok = await ShareCardExportService.savePNG(pngData)
        await MainActor.run {
            busyAction = nil
            if ok {
                announce(ShareCardPolicy.saveSuccessToast)
            } else {
                saveFailed = true
            }
        }
    }

    @MainActor
    private func announce(_ text: String) {
        toast = text
        UIAccessibility.post(notification: .announcement, argument: text)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if toast == text { toast = nil }
        }
    }

    private func previewWindowSize(fallback: CGSize) -> CGSize {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first {
            return window.bounds.size
        }
        return fallback
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
