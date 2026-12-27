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
    @State private var pendingDelete: ActivityTypeDTO?
    @State private var draftName = ""
    @State private var draftIcon = "star"
    @State private var draftMetric = "minutes"
    @State private var draftUnit = "分钟"

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("我的项目").font(DesignTokens.FontToken.planTitle)
                Text("管理所有打卡项目")
                    .font(DesignTokens.FontToken.caption)
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                Spacer()
                DCButton("新增项目") { beginCreate() }
                    .frame(width: 160)
                    .accessibilityIdentifier("activity.manage.create")
            }
            if let formMessage {
                DCDegradedBanner(formMessage)
            }
            content
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("我的项目")
        .accessibilityIdentifier("activity.manage.page")
        .task { await reload() }
        .sheet(isPresented: $showingCreate) { editorSheet(isCreate: true) }
        .sheet(item: $editing) { type in editorSheet(isCreate: false, type: type) }
        .sheet(item: $pendingDelete) { type in deleteSheet(type) }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && catalog.isEmpty {
            DCLoadingState("正在读取项目目录…")
        } else if let errorMessage, catalog.isEmpty {
            GrowthLoadError(message: errorMessage) { Task { await reload() } }
        } else if catalog.isEmpty {
            Text("还没有打卡项目，可以新增一个。")
                .foregroundStyle(DesignTokens.ColorToken.secondary)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(catalog, id: \.id) { type in
                        typeRow(type)
                    }
                }
            }
        }
    }

    private var catalog: [ActivityTypeDTO] {
        ActivityTypePolicy.catalogForManagement(session.activityTypeCatalog.isEmpty ? session.activityTypes : session.activityTypeCatalog)
    }

    private func typeRow(_ type: ActivityTypeDTO) -> some View {
        DCCard {
            HStack(spacing: 16) {
                ActivityGlyph(code: type.code, iconKey: type.iconKey, symbolSize: 28)
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 6) {
                    Text(type.name).font(DesignTokens.FontToken.body)
                    Text(ActivityTypePolicy.unitCaption(metricType: type.metricType, unit: type.unit))
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                        .accessibilityIdentifier("activity.manage.unit.\(type.name)")
                }
                Spacer()
                DCButton("编辑", kind: .secondary) { beginEdit(type) }
                    .frame(width: 100)
                    .accessibilityIdentifier("activity.manage.edit.\(type.name)")
                DCButton("删除", kind: .secondary) { pendingDelete = type }
                    .frame(width: 100)
                    .accessibilityIdentifier("activity.manage.delete.\(type.name)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("activity.manage.row.\(type.name)")
    }

    private func editorSheet(isCreate: Bool, type: ActivityTypeDTO? = nil) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isCreate ? "新增项目" : "编辑项目").font(DesignTokens.FontToken.cardTitle)
            TextField("项目名称，1 到 12 个字", text: $draftName)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("activity.manage.name")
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
            metricEditor(isCreate: isCreate)
            if let formMessage {
                DCDegradedBanner(formMessage)
            }
            DCButton(isCreate ? "添加" : "保存") {
                Task { await save(isCreate: isCreate, type: type) }
            }
            .accessibilityIdentifier("activity.manage.save")
            DCButton("取消", kind: .secondary) {
                showingCreate = false
                editing = nil
            }
        }
        .padding(28)
    }

    @ViewBuilder
    private func metricEditor(isCreate: Bool) -> some View {
        Picker("记录方式", selection: $draftMetric) {
            Text("分钟").tag("minutes")
            Text("次数").tag("count")
            Text("仅完成").tag("completion")
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("activity.manage.metric")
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
        if !isCreate {
            Text("如果这个项目已经有历史记录，就不能改记录方式或单位。")
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
        }
    }

    private func deleteSheet(_ type: ActivityTypeDTO) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("要删除这个项目吗？").font(DesignTokens.FontToken.cardTitle)
            Text(ActivityTypePolicy.deleteConfirmMessage)
                .accessibilityIdentifier("activity.manage.deleteConfirm")
            DCButton("确认删除") {
                Task { await delete(type) }
            }
            .accessibilityIdentifier("activity.manage.deleteConfirm.confirm")
            DCButton("先不删除", kind: .secondary) { pendingDelete = nil }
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
                iconKey: draftIcon,
                sortOrder: type.sortOrder,
                metricType: draftMetric,
                unit: ActivityTypePolicy.unit(for: draftMetric, preferred: draftUnit)
            ) {
                formMessage = message
                return
            }
            editing = nil
        }
        formMessage = nil
        await reload()
    }

    private func delete(_ type: ActivityTypeDTO) async {
        if let message = await session.deleteActivityType(id: type.id, version: type.version) {
            formMessage = message
            pendingDelete = nil
            return
        }
        pendingDelete = nil
        formMessage = "已删除。历史打卡记录和个人最佳都还在。"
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
