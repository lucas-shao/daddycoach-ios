import SwiftUI

public struct DCCard<Content: View>: View {
    private let fill: Color
    private let content: Content

    public init(fill: Color = DesignTokens.ColorToken.surface, @ViewBuilder content: () -> Content) {
        self.fill = fill
        self.content = content()
    }

    public var body: some View {
        content
            .padding(DesignTokens.Space.cardPadding)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous)
                    .stroke(DesignTokens.ColorToken.stroke, lineWidth: DesignTokens.Stroke.hairline)
            )
            .dcCardShadow()
    }
}

public struct DCButton: View {
    public enum Kind { case primary, secondary, choice, dad }

    private let title: String
    private let kind: Kind
    private let enabled: Bool
    private let action: () -> Void

    public init(_ title: String, kind: Kind = .primary, enabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.enabled = enabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity)
                .frame(height: DesignTokens.Touch.primaryHeight)
                .background(background)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .dcMinTouch()
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
    }

    private var background: Color {
        switch kind {
        case .primary: return DesignTokens.ColorToken.mustBlue
        case .secondary: return DesignTokens.ColorToken.mustFill
        case .choice: return DesignTokens.ColorToken.choice
        case .dad: return DesignTokens.ColorToken.dad
        }
    }

    private var foreground: Color {
        switch kind {
        case .secondary: return DesignTokens.ColorToken.mustBlue
        default: return .white
        }
    }
}

public struct DCBadge: View {
    public enum Tone { case must, choice, challenge, dad, amber }

    private let text: String
    private let tone: Tone

    public init(_ text: String, tone: Tone) {
        self.text = text
        self.tone = tone
    }

    public var body: some View {
        Text(text)
            .font(DesignTokens.FontToken.caption)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(background)
            .clipShape(Capsule())
    }

    private var background: Color {
        switch tone {
        case .must: return DesignTokens.ColorToken.mustFill
        case .choice: return DesignTokens.ColorToken.choiceFill
        case .challenge: return DesignTokens.ColorToken.challengeFill
        case .dad: return DesignTokens.ColorToken.noteFill
        case .amber: return DesignTokens.ColorToken.amberFill
        }
    }

    private var foreground: Color {
        switch tone {
        case .must: return DesignTokens.ColorToken.mustBlue
        case .choice: return DesignTokens.ColorToken.choiceStrong
        case .challenge: return DesignTokens.ColorToken.challenge
        case .dad: return DesignTokens.ColorToken.dad
        case .amber: return DesignTokens.ColorToken.amberInk
        }
    }
}

public struct DCModal<Content: View>: View {
    private let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        content
            .padding(28)
            .background(DesignTokens.ColorToken.surface)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.egg, style: .continuous))
            .dcCardShadow()
            .padding(40)
    }
}

public struct DCEmptyState: View {
    private let title: String
    private let detail: String
    public init(title: String, detail: String) {
        self.title = title
        self.detail = detail
    }

    public var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "moon.stars")
                .font(.system(size: 28))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            Text(title).font(DesignTokens.FontToken.cardTitle).foregroundStyle(DesignTokens.ColorToken.ink)
            Text(detail).font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }
}

public struct DCLoadingState: View {
    private let text: String
    public init(_ text: String = "正在准备今天的安排…") { self.text = text }
    public var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(text).font(DesignTokens.FontToken.caption).foregroundStyle(DesignTokens.ColorToken.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

public struct DCDegradedBanner: View {
    private let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.bubble")
            Text(text)
        }
        .font(DesignTokens.FontToken.caption)
        .foregroundStyle(DesignTokens.ColorToken.amberInk)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DesignTokens.ColorToken.amberFill)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
    }
}

public struct DCProgressRing: View {
    private let completed: Int
    private let planned: Int

    public init(completed: Int, planned: Int) {
        self.completed = completed
        self.planned = planned
    }

    public var body: some View {
        ZStack {
            Circle().stroke(DesignTokens.ColorToken.mustFill, lineWidth: 8)
            Circle()
                .trim(from: 0, to: planned == 0 ? 0 : CGFloat(completed) / CGFloat(planned))
                .stroke(DesignTokens.ColorToken.mustBlue, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(completed)/\(planned)")
                .font(DesignTokens.FontToken.mono)
                .foregroundStyle(DesignTokens.ColorToken.ink)
        }
        .frame(width: 64, height: 64)
        .accessibilityLabel("今日进度 \(completed) / \(planned)")
    }
}

public struct DadNoteCard: View {
    public var title: String
    public var content: String?
    public var hasAudio: Bool
    public var durationSec: Double?
    public var unread: Bool
    public var transcriptAvailable: Bool?
    public var transcript: String?
    public var isPlaying: Bool
    public var progress: Double
    public var onPlay: () -> Void

    @State private var expanded = false

    public init(
        title: String = "爸爸看完昨天总结想对你说",
        content: String?,
        hasAudio: Bool,
        durationSec: Double?,
        unread: Bool,
        transcriptAvailable: Bool?,
        transcript: String?,
        isPlaying: Bool = false,
        progress: Double = 0,
        onPlay: @escaping () -> Void
    ) {
        self.title = title
        self.content = content
        self.hasAudio = hasAudio
        self.durationSec = durationSec
        self.unread = unread
        self.transcriptAvailable = transcriptAvailable
        self.transcript = transcript
        self.isPlaying = isPlaying
        self.progress = progress
        self.onPlay = onPlay
    }

    public var body: some View {
        DCCard(fill: DesignTokens.ColorToken.noteFill) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(title, systemImage: "envelope")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(DesignTokens.ColorToken.dad)
                    Spacer()
                    if unread {
                        DCBadge("未读", tone: .dad)
                    }
                }
                if let content, !content.isEmpty {
                    Text(content)
                        .font(DesignTokens.FontToken.body)
                        .foregroundStyle(DesignTokens.ColorToken.ink)
                }
                if hasAudio {
                    Button(action: onPlay) {
                        HStack(spacing: 12) {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .frame(width: DesignTokens.Touch.notePlay, height: DesignTokens.Touch.notePlay)
                                .background(DesignTokens.ColorToken.dad)
                                .foregroundStyle(.white)
                                .clipShape(Circle())
                            VStack(alignment: .leading, spacing: 6) {
                                Text(isPlaying ? "暂停" : (durationSec.map { "\(Int($0.rounded())) 秒" } ?? "播放留言"))
                                    .foregroundStyle(DesignTokens.ColorToken.dad)
                                GeometryReader { proxy in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(DesignTokens.ColorToken.amberFill)
                                        Capsule()
                                            .fill(DesignTokens.ColorToken.dad)
                                            .frame(width: proxy.size.width * CGFloat(min(max(progress, 0), 1)))
                                    }
                                }
                                .frame(height: 6)
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                    .dcMinTouch()
                }
                if TranscriptRender.shouldShow(available: transcriptAvailable, transcript: transcript) {
                    DisclosureGroup(isExpanded: $expanded) {
                        Text(TranscriptRender.text(transcript) ?? "")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    } label: {
                        Text("自动转写")
                            .font(DesignTokens.FontToken.caption)
                    }
                }
            }
        }
    }
}

enum TranscriptRender {
    static func shouldShow(available: Bool?, transcript: String?) -> Bool {
        DomainBridge.shouldRenderTranscript(available: available, transcript: transcript)
    }

    static func text(_ transcript: String?) -> String? {
        DomainBridge.normalizedTranscript(transcript)
    }
}
