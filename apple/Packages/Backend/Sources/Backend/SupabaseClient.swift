import Foundation

/// Réponse de la fonction d'import : la séance lue par l'IA et le nombre d'imports gratuits restants.
public struct ImportResult: Decodable, Sendable, Equatable {
    public let workout: WorkoutImportDTO
    public let remaining: Int?
}

/// Client Supabase minimal (auth anonyme, consentements, fonction d'import) par appels HTTP directs.
/// Aucune clé secrète : seulement l'adresse du projet et la clé publique.
public actor SupabaseClient {
    private let config: SupabaseConfig
    private let transport: any HTTPTransport
    private let store: any AuthSessionStore
    private let now: @Sendable () -> Date
    private var session: AuthSession?

    public init(
        config: SupabaseConfig,
        transport: any HTTPTransport = URLSession.shared,
        store: any AuthSessionStore = InMemoryAuthSessionStore(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.config = config
        self.transport = transport
        self.store = store
        self.now = now
    }

    // MARK: - Session

    /// Session valide : réutilisée, rafraîchie si elle expire, ou créée (anonyme) au premier lancement.
    public func currentSession() async throws -> AuthSession {
        if session == nil { session = store.load() }
        if let existing = session {
            if !existing.isExpiring(at: now()) { return existing }
            if let refreshed = try? await refresh(existing) { return remember(refreshed) }
        }
        let created = try await signInAnonymously()
        return remember(created)
    }

    private func remember(_ newSession: AuthSession) -> AuthSession {
        session = newSession
        store.save(newSession)
        return newSession
    }

    private func forgetSession() {
        session = nil
        store.clear()
    }

    private func signInAnonymously() async throws -> AuthSession {
        let request = makeRequest(path: "/auth/v1/signup", method: "POST", body: Data("{}".utf8))
        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw ImportError.notAuthenticated }
        return try decodeSession(data)
    }

    private func refresh(_ existing: AuthSession) async throws -> AuthSession {
        let body = try JSONSerialization.data(withJSONObject: ["refresh_token": existing.refreshToken])
        let request = makeRequest(path: "/auth/v1/token?grant_type=refresh_token", method: "POST", body: body)
        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw ImportError.notAuthenticated }
        return try decodeSession(data)
    }

    private func decodeSession(_ data: Data) throws -> AuthSession {
        guard let token = try? JSONDecoder().decode(TokenResponse.self, from: data), let userID = token.user?.id else {
            throw ImportError.invalidResponse
        }
        return AuthSession(
            accessToken: token.accessToken,
            refreshToken: token.refreshToken,
            expiresAt: now().addingTimeInterval(TimeInterval(token.expiresIn ?? 3600)),
            userID: userID
        )
    }

    // MARK: - Consentements

    public func hasConsent(type: String) async throws -> Bool {
        let session = try await currentSession()
        let path = "/rest/v1/consents?select=accepted&type=eq.\(type)&order=created_at.desc&limit=1"
        let (data, response) = try await transport.send(makeRequest(path: path, method: "GET", bearer: session.accessToken))
        guard (200..<300).contains(response.statusCode) else { throw ImportError.server("HTTP \(response.statusCode)") }
        let rows = (try? JSONDecoder().decode([ConsentRow].self, from: data)) ?? []
        return rows.first?.accepted ?? false
    }

    public func grantConsent(type: String, version: String) async throws {
        let session = try await currentSession()
        let body = try JSONSerialization.data(withJSONObject: [
            "user_id": session.userID, "type": type, "version": version, "accepted": true,
        ] as [String: Any])
        let request = makeRequest(path: "/rest/v1/consents", method: "POST", body: body, bearer: session.accessToken, headers: ["Prefer": "return=minimal"])
        let (_, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw ImportError.server("HTTP \(response.statusCode)") }
    }

    // MARK: - Import

    public func importWorkout(imageData: Data, mimeType: String, today: String) async throws -> ImportResult {
        let body = try JSONSerialization.data(withJSONObject: [
            "image_base64": imageData.base64EncodedString(), "mime_type": mimeType, "today": today,
        ])
        for attempt in 0..<2 {
            let session = try await currentSession()
            let request = makeRequest(path: "/functions/v1/import-workout", method: "POST", body: body, bearer: session.accessToken)
            let (data, response) = try await transport.send(request)
            if response.statusCode == 401, attempt == 0 {
                forgetSession()   // jeton refusé : on repart d'une session neuve
                continue
            }
            return try Self.parseImport(data, status: response.statusCode)
        }
        throw ImportError.notAuthenticated
    }

    static func parseImport(_ data: Data, status: Int) throws -> ImportResult {
        let code = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error
        switch status {
        case 200..<300:
            guard let result = try? JSONDecoder().decode(ImportResult.self, from: data) else { throw ImportError.invalidResponse }
            return result
        case 401: throw ImportError.notAuthenticated
        case 403 where code == "consent_required": throw ImportError.consentRequired
        case 429: throw ImportError.quotaExceeded
        case 503: throw ImportError.disabled
        default: throw ImportError.server(code ?? "HTTP \(status)")
        }
    }

    // MARK: - Requêtes

    private func makeRequest(path: String, method: String, body: Data? = nil, bearer: String? = nil, headers: [String: String] = [:]) -> URLRequest {
        var request = URLRequest(url: URL(string: config.url.absoluteString + path)!)
        request.httpMethod = method
        request.timeoutInterval = 60
        request.httpBody = body
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        if let bearer { request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization") }
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        return request
    }

    private struct TokenResponse: Decodable {
        struct User: Decodable { let id: String }
        let accessToken: String
        let refreshToken: String
        let expiresIn: Int?
        let user: User?

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
            case user
        }
    }

    private struct ConsentRow: Decodable { let accepted: Bool }
    private struct ErrorBody: Decodable { let error: String }
}
