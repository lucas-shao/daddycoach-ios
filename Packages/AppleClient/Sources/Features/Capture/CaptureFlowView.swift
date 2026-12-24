import Algorithms
import Domain
import PhotosUI
import SwiftUI
import UIKit

public struct CaptureFlowView: View {
    @Bindable var session: AppSession
    let subject: CaptureSubject
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var viewSize: CGSize = .zero
    @State private var livePoints: [Point2D] = []

    public init(session: AppSession, subject: CaptureSubject) {
        self.session = session
        self.subject = subject
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(subject == .math ? "拍照圈题" : "拍照圈出要读的内容")
                    .font(DesignTokens.FontToken.planTitle)
                Spacer()
                if subject == .math {
                    Button("数学分步启发") { session.navigate(.mathEntry) }
                }
            }
            if session.captureImage == nil {
                captureChooser
            } else {
                selectionStage
            }
            if let guide = session.permissionGuide {
                DCDegradedBanner(guide)
                Button("打开系统设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .onAppear { session.captureSubject = subject }
        .onChange(of: pickerItem) { _, item in
            Task { await loadPicker(item) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            cameraSheet
        }
    }

    private var captureChooser: some View {
        DCCard {
            VStack(spacing: 16) {
                Text("遇到不会的题？拍下来圈一圈")
                    .font(DesignTokens.FontToken.cardTitle)
                HStack {
                    DCButton("拍一道题") {
                        Task {
                            if await session.prepareCameraIfNeeded() {
                                showCamera = true
                            }
                        }
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Text("从相册选")
                            .font(.system(size: 18, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: DesignTokens.Touch.primaryHeight)
                            .background(DesignTokens.ColorToken.mustFill)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
        }
    }

    private var selectionStage: some View {
        HStack(alignment: .top, spacing: 20) {
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("把不会的地方圈起来")
                        .font(DesignTokens.FontToken.cardTitle)
                    GeometryReader { proxy in
                        ZStack {
                            if let image = session.captureImage {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: proxy.size.width, height: proxy.size.height)
                            }
                            LassoCanvas(points: livePoints.isEmpty ? displayPoints(in: proxy.size) : livePoints)
                        }
                        .contentShape(Rectangle())
                        .gesture(drawGesture(in: proxy.size))
                        .onAppear { viewSize = proxy.size }
                        .onChange(of: proxy.size) { _, size in viewSize = size }
                    }
                    .frame(minHeight: 420)
                    HStack {
                        Button("重拍") {
                            session.captureImage = nil
                            session.clearLasso()
                            livePoints = []
                        }
                        Button("重画 / 调整圈选") {
                            session.clearLasso()
                            livePoints = []
                        }
                        Button("撤销") {
                            session.clearLasso()
                            livePoints = []
                        }
                        Spacer()
                        DCButton("认一认") { session.confirmLasso() }
                            .frame(width: 140)
                    }
                    if let failure = session.captureFailure {
                        DCDegradedBanner(failure)
                    }
                }
            }
            if session.mathState.phase == .confirmingText || session.mathState.phase == .recognizing || session.mathState.phase == .degraded {
                confirmPane
            }
        }
    }

    private var confirmPane: some View {
        DCCard {
            VStack(alignment: .leading, spacing: 12) {
                if session.mathState.phase == .recognizing {
                    DCLoadingState("正在认这道题…")
                }
                if session.mathState.isDegraded {
                    DCDegradedBanner(session.mathState.degradedMessage ?? ProductCopy.aiBusy)
                    Text("可以改用手输题目，不会白屏。")
                }
                if let preview = session.cropPreview {
                    Image(uiImage: preview).resizable().scaledToFit().frame(maxHeight: 160)
                }
                Text("确认题目")
                TextEditor(text: $session.recognizedText)
                    .frame(minHeight: 120)
                    .padding(8)
                    .background(DesignTokens.ColorToken.paperSoft)
                DCButton(subject == .english ? "就是这些句子，开始跟读" : "就是这道题，一起想一想") {
                    Task { await session.confirmRecognizedQuestion() }
                }
            }
        }
        .frame(maxWidth: 360)
    }

    private var cameraSheet: some View {
        VStack {
            CameraPreviewHost(session: session.cameraSession.session)
                .ignoresSafeArea()
            HStack {
                Button("取消") {
                    session.cameraSession.stop()
                    showCamera = false
                }
                Spacer()
                Button("拍照") {
                    Task {
                        await session.capturePhoto()
                        showCamera = false
                    }
                }
                .font(.system(size: 20, weight: .bold))
            }
            .padding()
        }
        .background(Color.black)
    }

    private func drawGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                livePoints.append(Point2D(x: value.location.x, y: value.location.y))
            }
            .onEnded { _ in
                session.updateLasso(displayPoints: livePoints, viewSize: size)
            }
    }

    private func displayPoints(in size: CGSize) -> [Point2D] {
        guard let image = session.captureImage, let cg = image.cgImage else { return [] }
        return session.captureNormalizedPoints.map {
            ImageGeometry.normalizedToDisplay(
                point: $0,
                imageWidth: Double(cg.width),
                imageHeight: Double(cg.height),
                viewWidth: Double(size.width),
                viewHeight: Double(size.height)
            )
        }
    }

    private func loadPicker(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            let data = try await SystemPhotoPicker().loadImageData(from: item)
            session.applyCapturedImage(data)
        } catch {
            session.banner = "相册里的这张图没有读出来"
        }
    }
}

struct LassoCanvas: View {
    let points: [Point2D]

    var body: some View {
        Canvas { context, _ in
            guard let first = points.first else { return }
            var path = Path()
            path.move(to: CGPoint(x: first.x, y: first.y))
            for point in points.dropFirst() {
                path.addLine(to: CGPoint(x: point.x, y: point.y))
            }
            context.stroke(path, with: .color(DesignTokens.ColorToken.selectionPath), lineWidth: DesignTokens.Stroke.selection)
        }
        .allowsHitTesting(false)
    }
}
