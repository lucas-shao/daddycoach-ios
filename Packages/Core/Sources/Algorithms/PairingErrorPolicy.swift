import Foundation
import Wire

public enum PairingErrorPolicy {
    public static let invalidOrExpiredCode = "配对码无效或已过期，请向爸爸要一个新的"
    public static let deviceAlreadyBound = "已经有一台有效学习设备，请先在爸爸端撤销旧设备后再配对"
    public static let rateLimited = "配对请求太频繁，请稍等一会儿再试"
    public static let invalidRequest = "配对信息不正确，请检查后再试"
    public static let serverUnavailable = "服务暂时不可用，请稍后再试"
    public static let networkUnavailable = "现在连不上，配对码还留着，请检查网络后再试"
    public static let unreadableResponse = "配对结果暂时读不出来，请稍后再试"
    public static let genericFailure = "这次配对没有成功，请稍后再试"

    private static let invalidPairingCodes: Set<String> = [
        "PAIRING_CODE_INVALID",
        "PAIRING_CODE_EXPIRED",
        "INVALID_PAIRING_CODE",
        "PAIRING_EXPIRED",
        "UNAUTHENTICATED"
    ]

    public static func userMessage(for error: Error) -> String {
        if isTransportFailure(error) {
            return networkUnavailable
        }
        if let apiError = error as? APIError {
            return userMessage(for: apiError)
        }
        return genericFailure
    }

    public static func userMessage(for error: APIError) -> String {
        switch error {
        case .unauthenticated:
            return invalidOrExpiredCode
        case .transport:
            return networkUnavailable
        case .decoding:
            return unreadableResponse
        case .http(let status, let code, let message, _, _):
            return userMessage(status: status, code: code, message: message)
        case .mathSwitchRequiresConfirm, .timeAnomalyConfirmRequired, .deviceRevoked, .missingIdempotencyKey:
            return genericFailure
        }
    }

    public static func userMessage(status: Int, code: String, message: String) -> String {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if status == 401 || invalidPairingCodes.contains(normalizedCode) {
            return invalidOrExpiredCode
        }
        if normalizedCode == "DEVICE_ALREADY_BOUND" {
            return deviceAlreadyBoundCopy(serverMessage: message)
        }
        if status == 429 {
            return chineseMessage(message) ?? rateLimited
        }
        if status >= 500 {
            return chineseMessage(message) ?? serverUnavailable
        }
        if (400..<500).contains(status) {
            return chineseMessage(message) ?? (status == 400 ? invalidRequest : genericFailure)
        }
        return chineseMessage(message) ?? genericFailure
    }

    public static func isTransportFailure(_ error: Error) -> Bool {
        if let apiError = error as? APIError, case .transport = apiError {
            return true
        }
        if error is URLError {
            return true
        }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain
    }

    static func deviceAlreadyBoundCopy(serverMessage: String) -> String {
        if let chinese = chineseMessage(serverMessage),
           chinese.contains("爸爸端"),
           chinese.contains("撤销") {
            return chinese
        }
        return deviceAlreadyBound
    }

    static func chineseMessage(_ raw: String?) -> String? {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else { return nil }
        // 解码层在信封缺失时会填「请求失败」，这不是后端业务说明。
        guard trimmed != "请求失败" else { return nil }
        let hasCJK = trimmed.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        return hasCJK ? trimmed : nil
    }
}
