import Foundation

public struct MultipartForm: Sendable {
    public var boundary: String
    public var fields: [(name: String, value: String)]
    public var files: [(name: String, filename: String, mimeType: String, data: Data)]

    public init(
        boundary: String = "dc-\(UUID().uuidString)",
        fields: [(name: String, value: String)] = [],
        files: [(name: String, filename: String, mimeType: String, data: Data)] = []
    ) {
        self.boundary = boundary
        self.fields = fields
        self.files = files
    }

    public var contentType: String {
        "multipart/form-data; boundary=\(boundary)"
    }

    public func encode() -> Data {
        var body = Data()
        let lineBreak = "\r\n"
        for field in fields {
            body.append("--\(boundary)\(lineBreak)")
            body.append("Content-Disposition: form-data; name=\"\(field.name)\"\(lineBreak)\(lineBreak)")
            body.append("\(field.value)\(lineBreak)")
        }
        for file in files {
            body.append("--\(boundary)\(lineBreak)")
            body.append("Content-Disposition: form-data; name=\"\(file.name)\"; filename=\"\(file.filename)\"\(lineBreak)")
            body.append("Content-Type: \(file.mimeType)\(lineBreak)\(lineBreak)")
            body.append(file.data)
            body.append(lineBreak)
        }
        body.append("--\(boundary)--\(lineBreak)")
        return body
    }
}

private extension Data {
    mutating func append(_ string: String) {
        if let data = string.data(using: .utf8) {
            append(data)
        }
    }
}
