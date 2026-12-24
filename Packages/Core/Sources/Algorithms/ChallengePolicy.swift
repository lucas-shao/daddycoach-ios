import Domain
import Foundation
import Wire

public enum ChallengePolicy {
    public static func emptyCopy(state: String) -> String {
        switch ChallengeBatchState(rawValue: state) {
        case .noHistory: return "今天没有待复习的题"
        case .allMastered: return "最近的难题都攻克啦"
        case .available, .none: return "想挑战就试试"
        }
    }

    public static func currentItem(in list: DailyChallengeListDTO) -> DailyChallengeItemDTO? {
        list.items.first(where: { $0.status != "completed" }) ?? list.items.last
    }

    public static func progressLabel(completed: Int, total: Int) -> String {
        "第 \(min(completed + 1, max(total, 1))) 道 / 共 \(total) 道"
    }

    public static func masteryCaption(mastery: String?, streak: Int?) -> String {
        WrongBookPolicy.progressLabel(mastery: mastery ?? "improving", streak: streak ?? 0)
    }

    public static func isDegraded(aiStatus: String?) -> Bool {
        AIDegradation.isDegraded(status: aiStatus)
    }

    public static func canResume(status: String) -> Bool {
        status != "completed"
    }
}
