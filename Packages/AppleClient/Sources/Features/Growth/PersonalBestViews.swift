import Algorithms
import Domain
import SwiftUI
import Wire

public struct PersonalBestView: View {
    @Bindable var session: AppSession
    @State private var items: [PersonalBestItemDTO] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    public init(session: AppSession) {
        self.session = session
        _items = State(initialValue: session.cachedPersonalBests ?? [])
        _isLoading = State(initialValue: session.cachedPersonalBests == nil)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            content
        }
        .task { await reload() }
        .accessibilityIdentifier("growth.personalBest")
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 6) {
                Text("个人最佳")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                Text(PersonalBestPolicy.subtitle)
                    .font(.system(size: 18))
                    .foregroundStyle(Color(red: 102 / 255, green: 111 / 255, blue: 128 / 255))
            }
            Spacer()
            Text(PersonalBestPolicy.recordCountCaption(visibleItems.count))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color(red: 194 / 255, green: 65 / 255, blue: 12 / 255))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color(red: 255 / 255, green: 247 / 255, blue: 237 / 255))
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(Color(red: 245 / 255, green: 213 / 255, blue: 181 / 255), lineWidth: 1)
                )
        }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && items.isEmpty {
            DCLoadingState("正在读取个人最佳…")
        } else if let errorMessage, items.isEmpty {
            GrowthLoadError(message: errorMessage) { Task { await reload() } }
        } else if visibleItems.isEmpty {
            VStack(spacing: 16) {
                Image(systemName: "trophy")
                    .font(.system(size: 42))
                    .foregroundStyle(DesignTokens.ColorToken.honey)
                Text(ProductCopy.firstPBEmpty)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let columns = Array(
                repeating: GridItem(.flexible(), spacing: 24),
                count: PersonalBestPolicy.gridColumnCount(recordCount: visibleItems.count)
            )
            ScrollView {
                LazyVGrid(columns: columns, spacing: 24) {
                    ForEach(visibleItems, id: \.activityTypeId) { item in
                        bestCard(item)
                    }
                }
            }
        }
    }

    private var catalog: [ActivityTypeDTO] {
        session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog
    }

    private var visibleItems: [PersonalBestItemDTO] {
        PersonalBestPolicy.recordedItems(items, catalog: catalog)
    }

    private func bestCard(_ item: PersonalBestItemDTO) -> some View {
        let type = ActivityTypeIdentity.catalogEntry(matching: item.activityTypeId, in: catalog)
        let display = ActivityMetricDisplayPolicy.resolvedDisplay(
            payloadUnit: item.unit,
            payloadMetricType: item.metricType,
            catalogUnit: type?.unit,
            catalogMetricType: type?.metricType
        )
        return DCCard {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    ActivityGlyph(code: type?.code ?? "", iconKey: type?.iconKey ?? "", symbolSize: 28)
                        .frame(width: 72, height: 72)
                        .background(DesignTokens.ColorToken.paperSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.name)
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(DesignTokens.ColorToken.ink)
                        Text(PersonalBestPolicy.metricLabel(metricType: display.metricType, unit: display.unit))
                            .font(.system(size: 16))
                            .foregroundStyle(Color(red: 138 / 255, green: 144 / 255, blue: 160 / 255))
                    }
                    Spacer()
                    Text(PersonalBestPolicy.badgeTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(red: 194 / 255, green: 65 / 255, blue: 12 / 255))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(red: 255 / 255, green: 247 / 255, blue: 237 / 255))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().stroke(Color(red: 245 / 255, green: 213 / 255, blue: 181 / 255), lineWidth: 1)
                        )
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(item.bestValue ?? 0)")
                        .font(.system(size: 84, weight: .bold))
                        .foregroundStyle(DesignTokens.ColorToken.ink)
                    Text(display.unit ?? "")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(DesignTokens.ColorToken.ink)
                }
                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                    Text(PersonalBestPolicy.achievedCaption(item.achievedAt))
                }
                .font(.system(size: 18))
                .foregroundStyle(Color(red: 102 / 255, green: 111 / 255, blue: 128 / 255))
            }
            .frame(maxWidth: .infinity, minHeight: 220, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("growth.personalBest.\(item.name)")
        .allowsHitTesting(!PersonalBestPolicy.cardsAreDisplayOnly)
    }

    private func reload() async {
        if let cached = session.cachedPersonalBests {
            items = cached
            isLoading = false
        } else {
            isLoading = true
        }
        errorMessage = nil
        await session.ensureActivityTypesAvailable()
        do {
            items = try await session.loadPersonalBests()
        } catch {
            if items.isEmpty {
                errorMessage = PairingErrorPolicy.isTransportFailure(error)
                    ? "现在连不上，个人最佳还在，请检查网络后再试"
                    : "个人最佳暂时读不出来，请稍后再试"
            }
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
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button {
                    if !session.path.isEmpty { session.path.removeLast() }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(DesignTokens.ColorToken.ink)
                        .frame(width: 56, height: 56)
                        .background(DesignTokens.ColorToken.surface)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(DesignTokens.ColorToken.stroke, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("返回")
                Text("突破记录").font(DesignTokens.FontToken.planTitle)
                Text(PersonalBestPolicy.compareHint)
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                Spacer()
            }
            filterBar
            content
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationBarHidden(true)
        .navigationBarBackButtonHidden(true)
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
