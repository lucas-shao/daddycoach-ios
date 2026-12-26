import Domain
import Foundation

public enum HTTPMethod {
    public static let get = "GET"
    public static let post = "POST"
    public static let put = "PUT"
    public static let patch = "PATCH"
    public static let delete = "DELETE"

    public static func isWrite(_ method: String) -> Bool {
        let upper = method.uppercased()
        return upper == post || upper == put || upper == patch || upper == delete
    }
}

public enum APIContract {
    /// 线上默认基址。Release 构建与真机 Debug 固定使用该值。
    public static let productionBaseURL = "https://daddycoach.me/api/v1"
    /// Debug 模拟器在未传入合法覆盖时使用的本机后端。
    public static let localSimulatorBaseURL = "http://127.0.0.1:8080/api/v1"
    /// Debug 构建可通过该进程环境变量覆盖 `baseURL`。
    public static let debugBaseURLEnvironmentKey = "DADDYCOACH_API_BASE_URL"
    public static let authorizationHeader = "Authorization"

    /// 解析后的 API 基址。
    /// Debug 模拟器：合法 `DADDYCOACH_API_BASE_URL` 优先，否则默认本机 `8080`。
    /// 真机 Debug 与全部 Release：默认/固定线上地址；Debug 仍允许环境变量覆盖。
    public static var baseURL: String {
        resolvedBaseURL(
            environmentValue: ProcessInfo.processInfo.environment[debugBaseURLEnvironmentKey],
            isDebug: isDebugBuild,
            isSimulator: isSimulatorRuntime
        )
    }

    public static var baseURLValue: URL {
        URL(string: baseURL) ?? URL(string: productionBaseURL)!
    }

    /// 纯函数：便于在 Linux 上覆盖 Debug / Release 与模拟器 / 真机组合。
    /// Release（`isDebug == false`）忽略环境变量，始终返回 `productionBaseURL`。
    /// Debug 下合法环境变量优先；未设置、空白或非法时，模拟器回退本机地址，真机回退线上地址。
    public static func resolvedBaseURL(
        environmentValue: String?,
        isDebug: Bool,
        isSimulator: Bool
    ) -> String {
        guard isDebug else { return productionBaseURL }
        if let normalized = normalizedOverride(environmentValue) {
            return normalized
        }
        if isSimulator {
            return localSimulatorBaseURL
        }
        return productionBaseURL
    }

    /// 兼容旧调用：`allowOverride == false` 视为 Release；`true` 视为真机 Debug（不启用模拟器本机默认）。
    public static func resolvedBaseURL(environmentValue: String?, allowOverride: Bool) -> String {
        resolvedBaseURL(
            environmentValue: environmentValue,
            isDebug: allowOverride,
            isSimulator: false
        )
    }

    private static var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    private static var isSimulatorRuntime: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    private static func normalizedOverride(_ environmentValue: String?) -> String? {
        guard let raw = environmentValue else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return normalizedAPIBaseURL(trimmed)
    }

    /// 将绝对或相对媒体地址解析为可请求 URL。相对路径拼到当前 `baseURL`。
    public static func resolveMediaURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let absolute = URL(string: trimmed),
           let scheme = absolute.scheme?.lowercased(),
           scheme == "http" || scheme == "https",
           let host = absolute.host,
           !host.isEmpty {
            return absolute
        }
        return URL(string: trimmed, relativeTo: baseURLValue)?.absoluteURL
    }

    /// 合法 `http` / `https` 且含 host 时返回去掉首尾空白与多余尾部斜杠的基址，否则 `nil`。
    public static func normalizedAPIBaseURL(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard var components = URLComponents(string: trimmed) else { return nil }
        guard let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return nil
        }
        guard let host = components.host, !host.isEmpty else { return nil }
        guard components.user == nil, components.password == nil else { return nil }
        guard components.query == nil, components.fragment == nil else { return nil }

        components.scheme = scheme
        var path = components.percentEncodedPath
        while path.hasSuffix("/") {
            path.removeLast()
        }
        components.percentEncodedPath = path

        let hostPart = host.contains(":") ? "[\(host)]" : host
        var result = "\(scheme)://\(hostPart)"
        if let port = components.port {
            result += ":\(port)"
        }
        if !path.isEmpty {
            result += path.hasPrefix("/") ? path : "/\(path)"
        }
        return result
    }

    public static let idempotencyHeader = "Idempotency-Key"
    public static let clientRequestIdHeader = "X-Client-Request-Id"
    public static let parentVerificationHeader = "X-Parent-Verification"
    public static let requestIdHeader = "X-Request-Id"
    public static let preferHeader = "Prefer"
    public static let preferRespondAsync = "respond-async"

    public static func bearer(_ token: String) -> String {
        "Bearer \(token)"
    }
}

public struct Endpoint<Response: Decodable & Sendable>: Sendable {
    public var method: String
    public var path: String
    public var query: [String: String]
    public var body: Data?
    public var requiresAuth: Bool
    public var parentVerificationToken: String?
    public var preferAsync: Bool
    public var extraHeaders: [String: String]
    public var contentType: String?

    public init(
        method: String,
        path: String,
        query: [String: String] = [:],
        body: Data? = nil,
        requiresAuth: Bool = true,
        parentVerificationToken: String? = nil,
        preferAsync: Bool = false,
        extraHeaders: [String: String] = [:],
        contentType: String? = nil
    ) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
        self.requiresAuth = requiresAuth
        self.parentVerificationToken = parentVerificationToken
        self.preferAsync = preferAsync
        self.extraHeaders = extraHeaders
        self.contentType = contentType
    }
}

public enum RequestFactory {
    public static func make<T: Decodable & Sendable>(
        endpoint: Endpoint<T>,
        deviceToken: String?,
        idempotencyKey: String?,
        requestId: String? = nil
    ) -> HTTPRequest {
        var headers: [String: String] = [
            "Accept": "application/json",
            "Content-Type": endpoint.contentType ?? "application/json"
        ]
        headers.merge(endpoint.extraHeaders) { _, new in new }

        if endpoint.requiresAuth, let deviceToken, !deviceToken.isEmpty {
            headers[APIContract.authorizationHeader] = APIContract.bearer(deviceToken)
        }
        if HTTPMethod.isWrite(endpoint.method) {
            if let idempotencyKey, !idempotencyKey.isEmpty {
                headers[APIContract.idempotencyHeader] = idempotencyKey
                headers[APIContract.clientRequestIdHeader] = idempotencyKey
            }
        }
        if let parent = endpoint.parentVerificationToken, !parent.isEmpty {
            headers[APIContract.parentVerificationHeader] = parent
        }
        if let requestId {
            headers[APIContract.requestIdHeader] = requestId
        }
        if endpoint.preferAsync {
            headers[APIContract.preferHeader] = APIContract.preferRespondAsync
        }
        return HTTPRequest(
            method: endpoint.method,
            path: endpoint.path,
            query: endpoint.query,
            headers: headers,
            body: endpoint.body,
            contentType: endpoint.contentType
        )
    }
}

public enum APIError: Error, Sendable, Equatable {
    case transport(String)
    case decoding(String)
    case http(status: Int, code: String, message: String, payload: APIErrorPayload?, requestId: String?)
    case mathSwitchRequiresConfirm(message: String, requestId: String?)
    case timeAnomalyConfirmRequired(payload: APIErrorPayload, message: String, requestId: String?)
    case unauthenticated
    case deviceRevoked
    case missingIdempotencyKey
}

public enum ResponseDecoder {
    public static func decode<T: Decodable & Sendable>(
        _ type: T.Type,
        response: HTTPResponse
    ) throws -> Delivery<T> {
        let decoder = JSONDecoder()
        if response.statusCode == 202 {
            let envelope = try decoder.decode(Envelope<JobTicket>.self, from: response.body)
            guard let ticket = envelope.data else {
                throw APIError.decoding("202 missing job ticket")
            }
            return .accepted(ticket)
        }

        if (200..<300).contains(response.statusCode) {
            if response.body.isEmpty, let empty = EmptyData() as? T {
                return .finished(empty)
            }
            let envelope = try decoder.decode(Envelope<T>.self, from: response.body)
            if envelope.code != "OK" && envelope.code != "ok" {
                throw APIError.http(
                    status: response.statusCode,
                    code: envelope.code,
                    message: envelope.message,
                    payload: nil,
                    requestId: envelope.requestId
                )
            }
            if let data = envelope.data {
                return .finished(data)
            }
            if let empty = EmptyData() as? T {
                return .finished(empty)
            }
            throw APIError.decoding("success envelope missing data")
        }

        let decoded = decodeErrorFields(from: response.body)
        let code = decoded.code
        let message = decoded.message
        let payload = decoded.payload
        let requestId = decoded.requestId

        if response.statusCode == 409, code == "STATE_CONFLICT", payload?.requiresConfirm == true {
            throw APIError.mathSwitchRequiresConfirm(message: message, requestId: requestId)
        }
        if response.statusCode == 422, code == "TIME_ANOMALY_CONFIRM_REQUIRED" {
            throw APIError.timeAnomalyConfirmRequired(
                payload: payload ?? APIErrorPayload(),
                message: message,
                requestId: requestId
            )
        }
        if response.statusCode == 401 {
            throw APIError.unauthenticated
        }
        if response.statusCode == 403, code == "DEVICE_REVOKED" {
            throw APIError.deviceRevoked
        }
        throw APIError.http(
            status: response.statusCode,
            code: code,
            message: message,
            payload: payload,
            requestId: requestId
        )
    }

    /// 宽松提取错误信封的 `code` / `message` / `data` / `requestId`。
    /// `data` 形态不匹配或缺少 `requestId` 时，仍保留后端业务码与文案，避免配对等流程把 4xx/5xx 误判成网络失败。
    static func decodeErrorFields(from body: Data) -> (code: String, message: String, payload: APIErrorPayload?, requestId: String?) {
        let decoder = JSONDecoder()
        if let envelope = try? decoder.decode(Envelope<APIErrorPayload>.self, from: body) {
            return (
                envelope.code,
                envelope.message.isEmpty ? "请求失败" : envelope.message,
                envelope.data,
                envelope.requestId
            )
        }
        if let loose = try? decoder.decode(LooseAPIErrorEnvelope.self, from: body) {
            let code = loose.code?.trimmingCharacters(in: .whitespacesAndNewlines)
            let message = loose.message?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (
                (code?.isEmpty == false ? code! : "UNKNOWN"),
                (message?.isEmpty == false ? message! : "请求失败"),
                loose.data,
                loose.requestId
            )
        }
        if let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
            let code = (object["code"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let message = (object["message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            var payload: APIErrorPayload?
            if let data = object["data"], JSONSerialization.isValidJSONObject(data),
               let dataJSON = try? JSONSerialization.data(withJSONObject: data) {
                payload = try? decoder.decode(APIErrorPayload.self, from: dataJSON)
            }
            return (
                (code?.isEmpty == false ? code! : "UNKNOWN"),
                (message?.isEmpty == false ? message! : "请求失败"),
                payload,
                object["requestId"] as? String
            )
        }
        return ("UNKNOWN", "请求失败", nil, nil)
    }
}

private struct LooseAPIErrorEnvelope: Decodable {
    var code: String?
    var message: String?
    var data: APIErrorPayload?
    var requestId: String?
}

public protocol APIClient: Sendable {
    func send<T: Decodable & Sendable>(_ endpoint: Endpoint<T>, idempotencyKey: String?) async throws -> Delivery<T>
}

public actor DefaultAPIClient: APIClient {
    private let transport: HTTPTransport
    private let tokenProvider: @Sendable () -> String?

    public init(transport: HTTPTransport, tokenProvider: @escaping @Sendable () -> String?) {
        self.transport = transport
        self.tokenProvider = tokenProvider
    }

    public func send<T: Decodable & Sendable>(_ endpoint: Endpoint<T>, idempotencyKey: String?) async throws -> Delivery<T> {
        if HTTPMethod.isWrite(endpoint.method) {
            guard let idempotencyKey, !idempotencyKey.isEmpty else {
                throw APIError.missingIdempotencyKey
            }
        }
        let request = RequestFactory.make(
            endpoint: endpoint,
            deviceToken: tokenProvider(),
            idempotencyKey: idempotencyKey
        )
        let response = try await transport.send(request)
        return try ResponseDecoder.decode(T.self, response: response)
    }
}
