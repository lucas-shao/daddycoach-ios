import SwiftUI

public struct PairingView: View {
    @Bindable var session: AppSession
    @State private var code = ""

    public init(session: AppSession) {
        self.session = session
    }

    public var body: some View {
        VStack(spacing: 24) {
            Text("欢迎来到 DaddyCoach")
                .font(DesignTokens.FontToken.homeTitle)
                .foregroundStyle(DesignTokens.ColorToken.ink)
            Text("请爸爸在手机上生成配对码，10 分钟内有效，只能用一次。")
                .font(DesignTokens.FontToken.body)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
                .multilineTextAlignment(.center)
            TextField("输入 6 位配对码", text: $code)
                .keyboardType(.numberPad)
                .font(.system(size: 28, weight: .semibold).monospacedDigit())
                .multilineTextAlignment(.center)
                .padding()
                .background(DesignTokens.ColorToken.paperSoft)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
                .frame(maxWidth: 360)
            if let error = session.pairingError {
                DCDegradedBanner(error)
                    .frame(maxWidth: 480)
            }
            DCButton(session.isLoading ? "正在配对…" : "完成配对") {
                Task { await session.bind(pairingCode: code) }
            }
            .frame(maxWidth: 360)
            .disabled(code.count < 4 || session.isLoading)
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignTokens.ColorToken.paper)
    }
}
