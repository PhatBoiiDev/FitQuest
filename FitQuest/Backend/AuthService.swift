import Foundation
import Observation

// MARK: - Domain types (backend-agnostic)

enum AuthProvider: String, Codable, Sendable {
    case local, email, google, apple
}

/// The app's notion of a signed-in user — deliberately independent of any SDK.
struct AuthUser: Identifiable, Codable, Equatable, Sendable {
    let id: String              // backend user id (e.g. Supabase uid)
    var email: String?
    var displayName: String?
    var provider: AuthProvider
}

enum AuthError: LocalizedError {
    case notConfigured          // backend not wired up yet
    case invalidCredentials
    case cancelled
    case message(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:     return "Sign-in isn't configured yet."
        case .invalidCredentials: return "Incorrect email or password."
        case .cancelled:         return "Sign-in was cancelled."
        case .message(let m):    return m
        }
    }
}

// MARK: - The swappable backend

/// The seam between the app and whatever provides auth. Swap the implementation
/// (Local → Supabase → your own server) without touching the rest of the app.
protocol AuthBackend {
    func currentUser() async -> AuthUser?
    func signUp(email: String, password: String) async throws -> AuthUser
    func signIn(email: String, password: String) async throws -> AuthUser
    func signInWithGoogle() async throws -> AuthUser
    func signOut() async throws
    /// Handle an auth deep link (OAuth redirect / magic link). Returns the
    /// signed-in user if the URL completed a sign-in, else nil.
    func handleOpenURL(_ url: URL) async -> AuthUser?
}

extension AuthBackend {
    /// Most backends don't use deep links — default no-op.
    func handleOpenURL(_ url: URL) async -> AuthUser? { nil }
}

// MARK: - What the UI talks to

/// Observable session the views read from. It owns the current state and
/// delegates the actual work to an injected `AuthBackend`.
@MainActor
@Observable
final class AuthController {
    enum Status: Equatable {
        case unknown                 // before restore() runs
        case signedOut
        case signedIn(AuthUser)
    }

    private(set) var status: Status = .unknown
    private(set) var isBusy = false

    var currentUser: AuthUser? {
        if case .signedIn(let user) = status { return user }
        return nil
    }
    var isSignedIn: Bool { currentUser != nil }

    private let backend: AuthBackend
    init(backend: AuthBackend) { self.backend = backend }

    /// Restore any persisted session on launch.
    func restore() async {
        if let user = await backend.currentUser() {
            status = .signedIn(user)
        } else {
            status = .signedOut
        }
    }

    func signUp(email: String, password: String) async throws {
        try await run { try await backend.signUp(email: email, password: password) }
    }
    func signIn(email: String, password: String) async throws {
        try await run { try await backend.signIn(email: email, password: password) }
    }
    func signInWithGoogle() async throws {
        try await run { try await backend.signInWithGoogle() }
    }
    func signOut() async {
        try? await backend.signOut()
        status = .signedOut
    }

    /// Forward auth deep links (fitquest://auth-callback) to the backend.
    func handleOpenURL(_ url: URL) async {
        if let user = await backend.handleOpenURL(url) {
            status = .signedIn(user)
        }
    }

    private func run(_ work: () async throws -> AuthUser) async rethrows {
        isBusy = true
        defer { isBusy = false }
        status = .signedIn(try await work())
    }
}
