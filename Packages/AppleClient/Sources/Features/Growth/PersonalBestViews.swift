import Algorithms
import Domain
import SwiftUI
import Wire

public struct PersonalBestView: View {
    @Bindable var session: AppSession
    @State private var items: [PersonalBestItemDTO] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            GrowthSidebar(session: session, selected: .personalBest)
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("成长记录").font(DesignTokens.FontToken.planTitle)
                    Text("个人最佳 · \(PersonalBestPolicy.compareHint)")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Spacer()
                    Button("全部突破记录") {
                        session.navigate(.personalBestHistory(activityTypeId: PersonalBestPolicy.allTypesFilterId))
                    }
                    .dcMinTouch()
                }
                content
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("个人最佳")
        .task { await reload() }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && items.isEmpty {
            DCLoadingState("正在读取个人最佳…")
        } else if let errorMessage, items.isEmpty {
            GrowthLoadError(message: errorMessage) { Task { await reload() } }
        } else if visibleItems.isEmpty {
            DCEmptyState(title: ProductCopy.firstPBEmpty, detail: "记下第一次成绩后，这里会留下你自己的最好记录")
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                    ForEach(visibleItems, id: \.activityTypeId) { item in
                        bestCard(item)
                    }
                }
            }
        }
    }

    private var visibleItems: [PersonalBestItemDTO] {
        PersonalBestPolicy.quantifiableItems(items, catalog: session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog)
    }

    private func bestCard(_ item: PersonalBestItemDTO) -> some View {
        Button {
            session.navigate(.personalBestHistory(activityTypeId: item.activityTypeId))
        } label: {
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(item.name).font(DesignTokens.FontToken.cardTitle).foregroundStyle(DesignTokens.ColorToken.ink)
                        Spacer()
                        DCBadge("个人最佳", tone: .amber)
                    }
                    if PersonalBestPolicy.hasRecord(item) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(item.bestValue ?? 0)")
                                .font(DesignTokens.FontToken.pbNumber)
                                .foregroundStyle(DesignTokens.ColorToken.ink)
                            Text(item.unit ?? "")
                                .font(DesignTokens.FontToken.cardTitle)
                                .foregroundStyle(DesignTokens.ColorToken.ink)
                        }
                        Text(PersonalBestPolicy.achievedCaption(item.achievedAt))
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                        Text(PersonalBestPolicy.breakthroughCountCaption(item.recentEvents))
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                        eventChips(item)
                    } else {
                        Text(ProductCopy.firstPBEmpty)
                            .font(DesignTokens.FontToken.cardTitle)
                            .foregroundStyle(DesignTokens.ColorToken.ink)
                        Text("这个项目还没有成绩，等你来记下第一次。")
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
    }

    private func eventChips(_ item: PersonalBestItemDTO) -> some View {
        let events = Array((item.recentEvents ?? []).prefix(4).reversed())
        return HStack {
            ForEach(Array(events.enumerated()), id: \.offset) { index, event in
                let latest = index == events.count - 1
                Text("\(event.newValue) \(item.unit ?? "")")
                    .font(DesignTokens.FontToken.caption)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(latest ? DesignTokens.ColorToken.amberFill : DesignTokens.ColorToken.paperSoft)
                    .foregroundStyle(latest ? DesignTokens.ColorToken.amberInk : DesignTokens.ColorToken.ink)
                    .clipShape(Capsule())
            }
        }
    }

    private func reload() async {
        isLoading = true
        errorMessage = nil
        await session.refreshActivityTypes()
        do {
            items = try await session.loadPersonalBests()
        } catch {
            errorMessage = PairingErrorPolicy.isTransportFailure(error)
                ? "现在连不上，个人最佳还在，请检查网络后再试"
                : "个人最佳暂时读不出来，请稍后再试"
        }
        isLoading = false
    }
}

public struct PersonalBestHistoryView: View {
    @Bindable var session: AppSession
    let initialTypeId: String
    @State private var selectedTypeId: String
    @State private var events: [BreakthroughEventDTO] = []
    @State private var bests: [PersonalBestItemDTO] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    public init(session: AppSession, activityTypeId: String) {
        self.session = session
        self.initialTypeId = activityTypeId
        _selectedTypeId = State(initialValue: activityTypeId)
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            GrowthSidebar(session: session, selected: .personalBest)
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("突破记录").font(DesignTokens.FontToken.planTitle)
                    Text(PersonalBestPolicy.compareHint)
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Spacer()
                }
                filterBar
                content
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("突破记录")
        .task(id: selectedTypeId) { await reload() }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                chip("全部", selected: selectedTypeId.isEmpty) { selectedTypeId = "" }
                ForEach(bests, id: \.activityTypeId) { item in
                    chip(item.name, selected: selectedTypeId == item.activityTypeId) {
                        selectedTypeId = item.activityTypeId
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && events.isEmpty {
            DCLoadingState("正在读取突破记录…")
        } else if let errorMessage, events.isEmpty {
            GrowthLoadError(message: errorMessage) { Task { await reload() } }
        } else if events.isEmpty {
            DCEmptyState(title: ProductCopy.firstPBEmpty, detail: "每一次比自己更好的成绩，都会温柔地记在这里")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(events.enumerated()), id: \.offset) { _, event in
                        DCCard {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(event.name ?? "个人最佳").font(DesignTokens.FontToken.cardTitle)
                                    Spacer()
                                    DCBadge("新纪录", tone: .amber)
                                }
                                Text("\(event.newValue) \(event.unit ?? "")")
                                    .font(DesignTokens.FontToken.pbTitle)
                                Text(PersonalBestPolicy.improvementCaption(
                                    previousValue: event.previousValue,
                                    newValue: event.newValue,
                                    delta: event.delta,
                                    unit: event.unit
                                ))
                                .foregroundStyle(DesignTokens.ColorToken.secondary)
                                Text(GrowthDailyDetailPolicy.dateTimeCaption(event.achievedAt ?? ""))
                                    .font(DesignTokens.FontToken.caption)
                                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(selected ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.surface)
            .clipShape(Capsule())
    }

    private func reload() async {
        isLoading = true
        errorMessage = nil
        do {
            bests = try await session.loadPersonalBests()
            events = try await session.loadPersonalBestEvents(activityTypeId: selectedTypeId)
        } catch {
            errorMessage = PairingErrorPolicy.isTransportFailure(error)
                ? "现在连不上，突破记录还在，请检查网络后再试"
                : "突破记录暂时读不出来，请稍后再试"
        }
        isLoading = false
    }
}
