import Algorithms
import Domain
import SwiftUI
import Wire

public struct PendingSyncView: View {
    @Bindable var session: AppSession
    @State private var pendingDiscardId: String?

    public init(session: AppSession) {
        self.session = session
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(PendingOutboxPolicy.reviewTitle)
                .font(DesignTokens.FontToken.planTitle)
            Text("这些记录还没同步完。可以先看内容，确认不需要后再丢掉。丢掉不会删云端已经记下的成绩。")
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            if session.pendingOutboxRows.isEmpty {
                Text(PendingOutboxPolicy.emptyCopy)
                    .font(DesignTokens.FontToken.body)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(session.pendingOutboxRows) { row in
                            DCCard {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(row.title)
                                        .font(DesignTokens.FontToken.cardTitle)
                                    Text(row.detail)
                                        .font(DesignTokens.FontToken.caption)
                                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                                    if row.canDiscard {
                                        DCButton(PendingOutboxPolicy.discardTitle, kind: .secondary) {
                                            pendingDiscardId = row.id
                                        }
                                        .accessibilityIdentifier("pendingSync.discard.\(row.id)")
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Spacer()
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("待同步")
        .task {
            await session.refreshActivityTypes()
            session.refreshPendingOutbox()
        }
        .alert("丢掉这条待同步记录？", isPresented: Binding(
            get: { pendingDiscardId != nil },
            set: { if !$0 { pendingDiscardId = nil } }
        )) {
            Button("丢掉", role: .destructive) {
                if let id = pendingDiscardId {
                    session.discardPendingOutboxItem(id: id)
                }
                pendingDiscardId = nil
            }
            Button("先留着", role: .cancel) {
                pendingDiscardId = nil
            }
        } message: {
            Text(PendingOutboxPolicy.discardConfirm)
        }
    }
}
