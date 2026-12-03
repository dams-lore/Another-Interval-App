import Foundation
import Testing
import Backend

@Suite struct BackendTests {
    @Test func moduleNameIsStable() {
        #expect(Backend.moduleName == "Backend")
    }

    @Test func configNeedsHostAndKey() {
        #expect(SupabaseConfig(host: "", publishableKey: "k") == nil)
        #expect(SupabaseConfig(host: "x.supabase.co", publishableKey: "") == nil)
        #expect(SupabaseConfig(host: "x.supabase.co", publishableKey: "k")?.url.absoluteString == "https://x.supabase.co")
    }

    @Test func sessionExpiryUsesAMargin() {
        let now = Date(timeIntervalSince1970: 1_000)
        let fresh = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: now.addingTimeInterval(3_600), userID: "u")
        #expect(fresh.isExpiring(at: now) == false)
        let soon = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: now.addingTimeInterval(30), userID: "u")
        #expect(soon.isExpiring(at: now))
    }

    @Test func inMemoryStoreKeepsAndClearsTheSession() {
        let store = InMemoryAuthSessionStore()
        #expect(store.load() == nil)
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: Date(), userID: "u")
        store.save(session)
        #expect(store.load() == session)
        store.clear()
        #expect(store.load() == nil)
    }
}

/// Transport factice : renvoie des réponses prédéfinies, dans l'ordre, et garde les requêtes reçues.
actor FakeTransport: HTTPTransport {
    private var queue: [(status: Int, body: String)]
    private(set) var requests: [URLRequest] = []

    init(_ queue: [(status: Int, body: String)]) { self.queue = queue }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let next = queue.isEmpty ? (status: 500, body: "{}") : queue.removeFirst()
        let response = HTTPURLResponse(url: request.url!, statusCode: next.status, httpVersion: nil, headerFields: nil)!
        return (Data(next.body.utf8), response)
    }
}

@Suite struct SupabaseClientTests {
    private let config = SupabaseConfig(host: "test.supabase.co", publishableKey: "pub-key")!
    private let tokenJSON = #"{"access_token":"AT1","refresh_token":"RT1","expires_in":3600,"user":{"id":"user-1"}}"#
    private let workoutJSON = #"{"workout":{"name":"Fran","format":"for_time","cap_time":null,"rounds":null,"interval_seconds":null,"steps":[{"type":"reps","movement":"Thrusters","value":21,"unit":null,"weight":43,"notes":null}]},"remaining":2}"#

    private func makeClient(_ transport: FakeTransport, store: InMemoryAuthSessionStore = InMemoryAuthSessionStore(), clock: Date = Date(timeIntervalSince1970: 1_000)) -> SupabaseClient {
        SupabaseClient(config: config, transport: transport, store: store, now: { clock })
    }

    @Test func createsAnAnonymousSessionOnceAndReusesIt() async throws {
        let transport = FakeTransport([(200, tokenJSON)])
        let store = InMemoryAuthSessionStore()
        let client = makeClient(transport, store: store)
        let first = try await client.currentSession()
        let second = try await client.currentSession()
        #expect(first == second)
        #expect(first.userID == "user-1")
        #expect(store.load() == first)
        let requests = await transport.requests
        #expect(requests.count == 1)
        #expect(requests[0].url?.path == "/auth/v1/signup")
        #expect(requests[0].value(forHTTPHeaderField: "apikey") == "pub-key")
    }

    @Test func reusesAStoredSessionAcrossLaunches() async throws {
        let stored = AuthSession(accessToken: "OLD", refreshToken: "R", expiresAt: Date(timeIntervalSince1970: 1_000 + 3_600), userID: "u")
        let transport = FakeTransport([])
        let client = makeClient(transport, store: InMemoryAuthSessionStore(session: stored))
        #expect(try await client.currentSession() == stored)
        #expect(await transport.requests.isEmpty)
    }

    @Test func refreshesAnExpiredSession() async throws {
        let expired = AuthSession(accessToken: "OLD", refreshToken: "RT0", expiresAt: Date(timeIntervalSince1970: 500), userID: "u")
        let transport = FakeTransport([(200, tokenJSON)])
        let client = makeClient(transport, store: InMemoryAuthSessionStore(session: expired))
        let session = try await client.currentSession()
        #expect(session.accessToken == "AT1")
        let request = try #require(await transport.requests.first)
        #expect(request.url?.absoluteString.contains("grant_type=refresh_token") == true)
    }

    @Test func fallsBackToANewAnonymousSessionWhenRefreshFails() async throws {
        let expired = AuthSession(accessToken: "OLD", refreshToken: "RT0", expiresAt: Date(timeIntervalSince1970: 500), userID: "u")
        let transport = FakeTransport([(400, #"{"error":"bad"}"#), (200, tokenJSON)])
        let client = makeClient(transport, store: InMemoryAuthSessionStore(session: expired))
        #expect(try await client.currentSession().accessToken == "AT1")
        #expect(await transport.requests.count == 2)
    }

    @Test func readsTheConsentState() async throws {
        let yes = makeClient(FakeTransport([(200, tokenJSON), (200, #"[{"accepted":true}]"#)]))
        #expect(try await yes.hasConsent(type: "ai_photo_import"))
        let no = makeClient(FakeTransport([(200, tokenJSON), (200, "[]")]))
        #expect(try await no.hasConsent(type: "ai_photo_import") == false)
    }

    @Test func grantingConsentPostsTheChoiceWithTheUserToken() async throws {
        let transport = FakeTransport([(200, tokenJSON), (201, "")])
        let client = makeClient(transport)
        try await client.grantConsent(type: "ai_photo_import", version: "v1")
        let request = try #require(await transport.requests.last)
        #expect(request.url?.path == "/rest/v1/consents")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer AT1")
        let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        #expect(body.contains("user-1"))
        #expect(body.contains("ai_photo_import"))
    }

    @Test func importReturnsTheWorkoutAndRemainingQuota() async throws {
        let transport = FakeTransport([(200, tokenJSON), (200, workoutJSON)])
        let result = try await makeClient(transport).importWorkout(imageData: Data([1, 2, 3]), mimeType: "image/jpeg", today: "30/11/2026")
        #expect(result.workout.name == "Fran")
        #expect(result.remaining == 2)
        let request = try #require(await transport.requests.last)
        #expect(request.url?.path == "/functions/v1/import-workout")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer AT1")
    }

    @Test func importMapsServerRefusals() async throws {
        let consent = makeClient(FakeTransport([(200, tokenJSON), (403, #"{"error":"consent_required"}"#)]))
        await #expect(throws: ImportError.consentRequired) {
            _ = try await consent.importWorkout(imageData: Data(), mimeType: "image/jpeg", today: "x")
        }
        let quota = makeClient(FakeTransport([(200, tokenJSON), (429, #"{"error":"quota_exceeded"}"#)]))
        await #expect(throws: ImportError.quotaExceeded) {
            _ = try await quota.importWorkout(imageData: Data(), mimeType: "image/jpeg", today: "x")
        }
        let off = makeClient(FakeTransport([(200, tokenJSON), (503, #"{"error":"import_disabled"}"#)]))
        await #expect(throws: ImportError.disabled) {
            _ = try await off.importWorkout(imageData: Data(), mimeType: "image/jpeg", today: "x")
        }
        let broken = makeClient(FakeTransport([(200, tokenJSON), (422, #"{"error":"invalid_ai_output"}"#)]))
        await #expect(throws: ImportError.server("invalid_ai_output")) {
            _ = try await broken.importWorkout(imageData: Data(), mimeType: "image/jpeg", today: "x")
        }
    }

    @Test func importRetriesOnceWithAFreshSessionWhenTheTokenIsRefused() async throws {
        let transport = FakeTransport([(200, tokenJSON), (401, "{}"), (200, tokenJSON), (200, workoutJSON)])
        let result = try await makeClient(transport).importWorkout(imageData: Data([1]), mimeType: "image/jpeg", today: "x")
        #expect(result.workout.name == "Fran")
        #expect(await transport.requests.count == 4)
    }
}
