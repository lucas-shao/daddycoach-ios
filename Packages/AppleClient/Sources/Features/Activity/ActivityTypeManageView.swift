import Algorithms
import Domain
import SwiftUI
import Wire

public struct ActivityTypeManageView: View {
    @Bindable var session: AppSession
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var formMessage: String?
    @State private var showingCreate = false
    @State private var editing: ActivityTypeDTO?
    @State private var pendingDeactivate: ActivityTypeDTO?
    @State private var draftName = ""
    @State private var draftIcon = "star"
    @State private var draftMetric = "minutes"
    @State private var draftUnit = "分钟"

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("我的项目").font(DesignTokens.FontToken.planTitle)
                Text("预置项目和自己添加的项目")
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                Spacer()
                DCButton("新增自定义项目") { beginCreate() }
                    .frame(width: 200)
            }
            if let formMessage {
                DCDegradedBanner(formMessage)
            }
            content
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("我的项目")
        .task { await reload() }
        .sheet(isPresented: $showingCreate) { editorSheet(isCreate: true) }
        .sheet(item: $editing) { type in editorSheet(isCreate: false, type: type) }
        .sheet(item: $pendingDeactivate) { type in deactivateSheet(type) }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && catalog.isEmpty {
            DCLoadingState("正在读取项目目录…")
        } else if let errorMessage, catalog.isEmpty {
            GrowthLoadError(message: errorMessage) { Task { await reload() } }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    section(title: "预置项目", items: catalog.filter(\.isPreset))
                    section(title: "自定义项目", items: catalog.filter { !$0.isPreset })
                }
            }
        }
    }

    private var catalog: [ActivityTypeDTO] {
        ActivityTypePolicy.catalogForManagement(session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog)
    }

    private func section(title: String, items: [ActivityTypeDTO]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(DesignTokens.FontToken.cardTitle)
            if items.isEmpty {
                Text(title == "自定义项目" ? "还没有自定义项目，可以新增一个自己的练习。" : "预置项目暂时读不到")
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
            } else {
                ForEach(items, id: \.id) { type in
                    typeRow(type)
                }
            }
        }
    }

    private func typeRow(_ type: ActivityTypeDTO) -> some View {
        DCCard {
            HStack(spacing: 16) {
                Image(systemName: ActivityIcon.systemName(code: type.code, iconKey: type.iconKey))
                    .font(.system(size: 28))
                    .foregroundStyle(DesignTokens.ColorToken.dad)
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(type.name).font(DesignTokens.FontToken.body)
                        DCBadge(type.isPreset ? "预置" : "自定义", tone: type.isPreset ? .must : .choice)
                        DCBadge(type.isActive ? "启用" : "已停用", tone: type.isActive ? .choice : .amber)
                    }
                    Text(ActivityTypePolicy.unitCaption(metricType: type.metricType, unit: type.unit))
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    if !type.isPreset {
                        Text(ActivityTypePolicy.unitProtectionMessage(hasRecords: false))
                            .font(DesignTokens.FontToken.caption)
                            .foregroundStyle(DesignTokens.ColorToken.secondary)
                    }
                }
                Spacer()
                if !type.isPreset {
                    DCButton("编辑", kind: .secondary) { beginEdit(type) }
                        .frame(width: 100)
                    if type.isActive {
                        DCButton("停用", kind: .secondary) { pendingDeactivate = type }
                            .frame(width: 100)
                    } else {
                        DCButton("重新启用", kind: .secondary) {
                            Task { await reactivate(type) }
                        }
                        .frame(width: 120)
                    }
                }
            }
        }
    }

    private func editorSheet(isCreate: Bool, type: ActivityTypeDTO? = nil) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isCreate ? "新增自定义项目" : "编辑项目").font(DesignTokens.FontToken.cardTitle)
            TextField("项目名称，1 到 12 个字", text: $draftName)
                .textFieldStyle(.roundedBorder)
            Text("图标").font(DesignTokens.FontToken.caption)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(ActivityTypePolicy.iconCatalog, id: \.key) { icon in
                        Button {
                            draftIcon = icon.key
                        } label: {
                            VStack {
                                Image(systemName: ActivityIcon.systemName(code: "custom", iconKey: icon.key))
                                Text(icon.label).font(DesignTokens.FontToken.caption)
                            }
                            .padding(10)
                            .background(draftIcon == icon.key ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.paperSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if isCreate {
                Picker("记录方式", selection: $draftMetric) {
                    Text("分钟").tag("minutes")
                    Text("次数").tag("count")
                    Text("仅完成").tag("completion")
                }
                .pickerStyle(.segmented)
                .onChange(of: draftMetric) { _, metric in
                    draftUnit = ActivityTypePolicy.unit(for: metric, preferred: draftUnit) ?? ""
                }
                if draftMetric == "count" {
                    Picker("单位", selection: $draftUnit) {
                        Text("个").tag("个")
                        Text("次").tag("次")
                    }
                    .pickerStyle(.segmented)
                } else if draftMetric == "minutes" {
                    Text("时长固定记分钟").foregroundStyle(DesignTokens.ColorToken.secondary)
                } else {
                    Text("仅完成项目不记成绩，也不参与个人最佳。")
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
            } else if let type {
                Text(ActivityTypePolicy.unitCaption(metricType: type.metricType, unit: type.unit))
                Text(ActivityTypePolicy.unitProtectionMessage(hasRecords: true))
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
            }
            if let formMessage {
                DCDegradedBanner(formMessage)
            }
            DCButton(isCreate ? "添加" : "保存") {
                Task { await save(isCreate: isCreate, type: type) }
            }
            DCButton("取消", kind: .secondary) {
                showingCreate = false
                editing = nil
            }
        }
        .padding(28)
    }

    private func deactivateSheet(_ type: ActivityTypeDTO) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("要停用这个项目吗？").font(DesignTokens.FontToken.cardTitle)
            Text(ActivityTypePolicy.deactivateConfirmMessage(name: type.name))
            DCButton("确认停用") {
                Task { await deactivate(type) }
            }
            DCButton("先不停用", kind: .secondary) { pendingDeactivate = nil }
        }
        .padding(28)
    }

    private func beginCreate() {
        draftName = ""
        draftIcon = "star"
        draftMetric = "minutes"
        draftUnit = "分钟"
        formMessage = nil
        showingCreate = true
    }

    private func beginEdit(_ type: ActivityTypeDTO) {
        draftName = type.name
        draftIcon = type.iconKey
        draftMetric = type.metricType
        draftUnit = type.unit ?? ""
        formMessage = nil
        editing = type
    }

    private func save(isCreate: Bool, type: ActivityTypeDTO?) async {
        if isCreate {
            if let message = await session.createCustomActivityType(
                name: draftName,
                iconKey: draftIcon,
                metricType: draftMetric,
                unit: ActivityTypePolicy.unit(for: draftMetric, preferred: draftUnit)
            ) {
                formMessage = message
                return
            }
            showingCreate = false
        } else if let type {
            if let message = await session.patchActivityType(
                id: type.id,
                version: type.version,
                name: draftName,
                iconKey: draftIcon
            ) {
                formMessage = message
                return
            }
            editing = nil
        }
        formMessage = nil
        await reload()
    }

    private func deactivate(_ type: ActivityTypeDTO) async {
        if let message = await session.patchActivityType(
            id: type.id,
            version: type.version,
            isActive: false,
            removeFutureItems: true
        ) {
            formMessage = message
            pendingDeactivate = nil
            return
        }
        pendingDeactivate = nil
        formMessage = "已停用。历史记录还在，记一下和周计划会马上用到最新项目。"
        await reload()
    }

    private func reactivate(_ type: ActivityTypeDTO) async {
        if let message = await session.patchActivityType(id: type.id, version: type.version, isActive: true) {
            formMessage = message
            return
        }
        formMessage = nil
        await reload()
    }

    private func reload() async {
        isLoading = true
        errorMessage = nil
        await session.refreshActivityTypeCatalog()
        if catalog.isEmpty {
            errorMessage = "项目目录暂时读不出来，请稍后再试"
        }
        isLoading = false
    }
}

extension ActivityTypeDTO: Identifiable {}
