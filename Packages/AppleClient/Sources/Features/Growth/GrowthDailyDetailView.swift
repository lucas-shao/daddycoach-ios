import Domain
import SwiftUI

/// 二级每日详情页已取消；保留入口以免旧路由失效，实际展示成长记录打卡日历。
public struct GrowthDailyDetailView: View {
    @Bindable var session: AppSession
    let date: String

    public init(session: AppSession, date: String) {
        self.session = session
        self.date = date
    }

    public var body: some View {
        GrowthRecordView(session: session, initialSegment: .calendar, initialDateISO: date)
    }
}
