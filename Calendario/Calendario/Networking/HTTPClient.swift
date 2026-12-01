//
//  HTTPClient.swift
//  Calendario
//
//  A small, protocol-oriented HTTP layer on top of URLSession.
//  Services describe *what* to call with an `Endpoint`; an `HTTPClient`
//  decides *how* (URLSession in the app, a stub in tests).
//

import Foundation

enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

/// Everything needed to build a request and turn its response into `Response`.
struct Endpoint<Response> {
    var baseURL: URL
    var path: String
    var method: HTTPMethod = .get
    var queryItems: [URLQueryItem] = []
    var headers: [String: String] = ["Accept": "application/json"]
    var body: Data? = nil
    var timeout: TimeInterval = 15
    var decode: (Data) throws -> Response

    func urlRequest() throws -> URLRequest {
        let url = baseURL.appending(path: path)
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw NetworkError.invalidURL
        }
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let finalURL = components.url else { throw NetworkError.invalidURL }

        var request = URLRequest(url: finalURL, timeoutInterval: timeout)
        request.httpMethod = method.rawValue
        for (field, value) in headers {
            request.setValue(value, forHTTPHeaderField: field)
        }
        request.httpBody = body
        return request
    }
}

extension Endpoint where Response: Decodable {
    /// Convenience for JSON APIs: decodes the body with `decoder`.
    init(baseURL: URL,
         path: String,
         method: HTTPMethod = .get,
         queryItems: [URLQueryItem] = [],
         body: Data? = nil,
         decoder: JSONDecoder = JSONDecoder()) {
        self.init(baseURL: baseURL, path: path, method: method, queryItems: queryItems, body: body) { data in
            try decoder.decode(Response.self, from: data)
        }
        if body != nil {
            headers["Content-Type"] = "application/json"
        }
    }
}

protocol HTTPClient {
    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response
}

/// URLSession-backed client with status-code handling and exponential-backoff
/// retries for transient failures (timeouts, 429, 5xx).
final class URLSessionHTTPClient: HTTPClient {
    static let shared = URLSessionHTTPClient()

    private let session: URLSession
    private let maxRetries: Int
    private let baseDelay: TimeInterval

    init(session: URLSession = .shared, maxRetries: Int = 2, baseDelay: TimeInterval = 0.5) {
        self.session = session
        self.maxRetries = maxRetries
        self.baseDelay = baseDelay
    }

    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        let request = try endpoint.urlRequest()
        var attempt = 0
        while true {
            do {
                return try await perform(request, decode: endpoint.decode)
            } catch let error as NetworkError where error.isRetryable && attempt < maxRetries {
                attempt += 1
                let delay = baseDelay * pow(2, Double(attempt - 1))
                log("retry \(attempt)/\(maxRetries) in \(delay)s after \(error)")
                try await Task.sleep(for: .seconds(delay))
            }
        }
    }

    private func perform<Response>(_ request: URLRequest, decode: (Data) throws -> Response) async throws -> Response {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            log("\(request.httpMethod ?? "") \(request.url?.absoluteString ?? "") failed: \(error.code.rawValue)")
            throw NetworkError(urlError: error)
        }

        guard let http = response as? HTTPURLResponse else { throw NetworkError.invalidResponse }
        log("\(request.httpMethod ?? "") \(request.url?.absoluteString ?? "") → \(http.statusCode) (\(data.count) bytes)")

        switch http.statusCode {
        case 200..<300:
            do {
                return try decode(data)
            } catch {
                throw NetworkError.decoding(error)
            }
        case 401, 403:
            throw NetworkError.unauthorized
        case 404:
            throw NetworkError.notFound
        case 429, 500..<600:
            throw NetworkError.server(status: http.statusCode)
        default:
            throw NetworkError.http(status: http.statusCode)
        }
    }

    private func log(_ message: String) {
        #if DEBUG
        print("🌐 \(message)")
        #endif
    }
}
