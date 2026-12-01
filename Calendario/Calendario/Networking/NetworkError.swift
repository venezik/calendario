//
//  NetworkError.swift
//  Calendario
//

import Foundation

enum NetworkError: LocalizedError {
    case invalidURL
    case invalidResponse
    case offline
    case timeout
    case unauthorized
    case notFound
    case server(status: Int)
    case http(status: Int)
    case decoding(Error)
    case transport(URLError)

    init(urlError: URLError) {
        switch urlError.code {
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff:
            self = .offline
        case .timedOut, .networkConnectionLost:
            self = .timeout
        default:
            self = .transport(urlError)
        }
    }

    /// Worth trying again after a short wait.
    var isRetryable: Bool {
        switch self {
        case .timeout, .server: true
        default: false
        }
    }

    var errorDescription: String? {
        switch self {
        case .invalidURL: "The request address was invalid."
        case .invalidResponse: "The server sent an unexpected response."
        case .offline: "You're offline. Check your connection and try again."
        case .timeout: "The server took too long to respond."
        case .unauthorized: "You're not allowed to do that."
        case .notFound: "That couldn't be found."
        case .server(let status): "The server had a problem (\(status)). Try again later."
        case .http(let status): "The request failed (\(status))."
        case .decoding: "The server's data was in an unexpected format."
        case .transport(let error): error.localizedDescription
        }
    }
}
