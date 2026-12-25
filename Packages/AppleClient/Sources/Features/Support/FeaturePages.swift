import Domain
import SwiftUI
import Wire

public struct ParentVerificationView: View {
    @Bindable var session: AppSession
    @State private var passphrase = ""
    public init(session: AppSession) { self.session = session }

    public var body: some View {
        VStack(spacing: 16) {
            Text("请爸爸输入家庭口令").font(DesignTokens.FontToken.cardTitle)
            SecureField("家庭口令", text: $passphrase)
                .textFieldStyle(.roundedBorder)
            DCButton("验证") {
                Task {
                    if await session.confirmParent(passphrase: passphrase) {
                        session.overlay = nil
                    }
                }
            }
        }
        .padding(32)
    }
}

public struct CapabilityProbeView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }
    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("阶段 0 设备能力").font(DesignTokens.FontToken.cardTitle)
            Text("相机权限：\(session.camera.currentPermission().rawValue)")
            Text("端侧中文识别：\(session.recognizer.isOnDeviceAvailable(locale: "zh-CN") ? "可用" : "不可用")")
            Text("端侧英文识别：\(session.recognizer.isOnDeviceAvailable(locale: "en-US") ? "可用" : "不可用")")
            DCButton("探测通知") {
                Task { _ = await session.notifications.requestAuthorization() }
            }
        }
    }
}
