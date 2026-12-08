import Foundation

/// Envoi d'une requête HTTP (remplaçable dans les tests).
public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

extension URLSession: HTTPTransport {
    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (body, response) = try await self.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ImportError.invalidResponse }
        return (body, http)
    }
}
