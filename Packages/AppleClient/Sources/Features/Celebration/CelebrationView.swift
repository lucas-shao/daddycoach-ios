import Algorithms
import Domain
import SwiftUI
import UIKit
import Wire

public struct CelebrationView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }

    public var body: some View {
        DCModal {
            VStack(spacing: 16) {
                HStack {
                    Spacer()
                    Button("跳过") {
                        session.audio.stopPlayback()
                        session.overlay = nil
                    }
                }
                Circle()
                    .fill(DesignTokens.ColorToken.noteFill)
                    .frame(width: 192, height: 192)
                    .overlay {
                        if let image = session.celebrationPhotoImage {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.system(size: 96))
                                .foregroundStyle(DesignTokens.ColorToken.dad)
                        }
                    }
                    .clipShape(Circle())
                    .accessibilityLabel("爸爸大头照")
                Text("你刷新自己的记录啦！")
                    .font(DesignTokens.FontToken.pbTitle)
                if let event = session.celebration?.breakthroughEvent {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(session.celebration?.record.unit == "分钟" ? "练习" : "成绩")
                        Text("\(event.newValue)")
                            .font(DesignTokens.FontToken.pbNumber)
                            .foregroundStyle(DesignTokens.ColorToken.dad)
                        Text(session.celebration?.record.unit ?? "")
                    }
                    Text("比上次最好成绩多了 \(event.delta) \(session.celebration?.record.unit ?? "")")
                } else {
                    Text("成绩以服务器确认为准")
                }
                if session.celebration?.celebration?.alsoCheckedIn == true {
                    Text("今天的小计划也完成啦")
                        .foregroundStyle(DesignTokens.ColorToken.choiceStrong)
                }
                DCCard(fill: DesignTokens.ColorToken.noteFill) {
                    HStack {
                        Button {
                            Task { await session.playCelebrationVoice() }
                        } label: {
                            Image(systemName: session.playback.isPlaying ? "pause.fill" : "play.fill")
                                .frame(width: 48, height: 48)
                                .background(DesignTokens.ColorToken.dad)
                                .foregroundStyle(.white)
                                .clipShape(Circle())
                        }
                        Text("爸爸给你的鼓励")
                        Spacer()
                    }
                }
                DCButton("好开心", kind: .dad) {
                    session.audio.stopPlayback()
                    session.overlay = nil
                }
                HStack {
                    Button("再听一次") { Task { await session.playCelebrationVoice() } }
                    Button("查看我的记录") {
                        session.overlay = nil
                        session.openGrowthPersonalBest()
                    }
                    Spacer()
                    Button(ShareCardPolicy.generateSingleCard) {
                        session.audio.stopPlayback()
                        if let record = session.celebration?.record {
                            session.presentSingleShareCard(record: record)
                        }
                    }
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(DesignTokens.ColorToken.mustBlue)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                    .background(DesignTokens.ColorToken.mustFill)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityLabel("生成打卡图")
                }
            }
        }
        .task {
            async let photo: Void = session.prepareCelebrationPresentation()
            let played: Bool
            if session.suppressCelebrationAutoPlay {
                session.suppressCelebrationAutoPlay = false
                played = false
            } else {
                async let voice = session.autoPlayCelebrationVoice()
                played = await voice
            }
            await photo
            if let eventId = session.celebration?.celebration?.eventId {
                let body = CelebrationReceiptRequest(presented: true, played: played, skipped: false)
                _ = try? await session.authorizedClient().send(
                    try Endpoints.celebrationReceipt(eventId: eventId, body: body),
                    idempotencyKey: UUID().uuidString
                )
            }
        }
    }
}
