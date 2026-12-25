import Algorithms
import Domain
import Foundation
import Wire

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession
    private let baseURL: URL

    public init(baseURL: URL = APIContract.baseURLValue, session: URLSession? = nil) {
        self.baseURL = baseURL
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.httpCookieAcceptPolicy = .never
            config.httpShouldSetCookies = false
            config.urlCache = nil
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var components = URLComponents(url: baseURL.appendingPathComponent(trim(request.path)), resolvingAgainstBaseURL: false)
        if !request.query.isEmpty {
            components?.queryItems = request.query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components?.url else {
            throw APIError.transport("invalid url")
        }
        var urlRequest = URLRequest(url: url, timeoutInterval: request.timeout)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        for (key, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }
        do {
            let (data, response) = try await session.data(for: urlRequest)
            let http = response as? HTTPURLResponse
            var headers: [String: String] = [:]
            http?.allHeaderFields.forEach { key, value in
                headers[String(describing: key)] = String(describing: value)
            }
            return HTTPResponse(statusCode: http?.statusCode ?? 0, headers: headers, body: data)
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.transport(String(describing: error))
        }
    }

    private func trim(_ path: String) -> String {
        path.hasPrefix("/") ? String(path.dropFirst()) : path
    }
}

public actor MediaPlaybackService {
    private let client: APIClient
    private var memoryTickets: [String: MediaPlaybackDTO] = [:]

    public init(client: APIClient) {
        self.client = client
    }

    /// 硬契约 3：播放前必须 POST /media/{id}/playback，签名 URL 只留内存。
    public func playback(mediaId: String) async throws -> MediaPlaybackDTO {
        if let cached = memoryTickets[mediaId],
           let expiry = PlaybackCachePolicy.parseExpiresAt(cached.expiresAt),
           PlaybackCachePolicy.isFresh(expiresAt: expiry, now: Date()) {
            return cached
        }
        let delivery = try await client.send(Endpoints.mediaPlayback(id: mediaId), idempotencyKey: UUID().uuidString)
        guard case .finished(let dto) = delivery else {
            throw APIError.decoding("playback should finish synchronously")
        }
        memoryTickets[mediaId] = dto
        return dto
    }

    public func downloadPlayback(mediaId: String, deviceToken: String?) async throws -> Data {
        let ticket = try await playback(mediaId: mediaId)
        guard let url = APIContract.resolveMediaURL(ticket.playbackURL) else {
            throw APIError.transport("invalid playback url")
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        if let deviceToken, !deviceToken.isEmpty {
            request.setValue(APIContract.bearer(deviceToken), forHTTPHeaderField: APIContract.authorizationHeader)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 403 || status == 410 {
            memoryTickets.removeValue(forKey: mediaId)
            throw APIError.http(status: status, code: status == 410 ? "MEDIA_EXPIRED" : "MEDIA_NOT_ACCESSIBLE", message: "留言暂时播不了", payload: nil, requestId: nil)
        }
        guard (200..<300).contains(status) else {
            throw APIError.transport("playback download failed")
        }
        return data
    }

    public func clear() {
        memoryTickets.removeAll()
    }
}
