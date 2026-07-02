import Foundation
#if canImport(Supabase)
import Supabase
#endif

// Supabase-backed auth. Reads credentials from `SupabaseConfig` (Secrets.plist).
// Without credentials — or if the SDK isn't linked — every online action throws
// `.notConfigured`, which the login screen surfaces; "CONTINUE OFFLINE" always works.
//
// To go live: copy Backend/Secrets.example.plist → Backend/Secrets.plist and
// fill in your project URL + anon key (see SupabaseConfig).

#if canImport(Supabase)

/// Real Supabase auth: email/password, session restore, Google OAuth via
/// `signInWithOAuth` (ASWebAuthenticationSession + the fitquest:// URL scheme).
struct SupabaseAuthBackend: AuthBackend {
    private let client: SupabaseClient?

    init(config: SupabaseConfig? = SupabaseConfig.current) {
        client = config.map { SupabaseClient(supabaseURL: $0.url, supabaseKey: $0.anonKey) }
    }

    func currentUser() async -> AuthUser? {
        guard let client else { return nil }
        guard let session = try? await client.auth.session else { return nil }
        return map(session.user)
    }

    func signUp(email: String, password: String) async throws -> AuthUser {
        guard let client else { throw AuthError.notConfigured }
        do {
            // Note: if "Confirm email" is enabled on the project, `session` is
            // nil until the link is clicked — the user still comes back here.
            let result = try await client.auth.signUp(email: email, password: password)
            return map(result.user)
        } catch {
            throw Self.mapError(error)
        }
    }

    func signIn(email: String, password: String) async throws -> AuthUser {
        guard let client else { throw AuthError.notConfigured }
        do {
            let session = try await client.auth.signIn(email: email, password: password)
            return map(session.user)
        } catch {
            throw Self.mapError(error)
        }
    }

    func signInWithGoogle() async throws -> AuthUser {
        guard let client else { throw AuthError.notConfigured }
        do {
            // Opens ASWebAuthenticationSession; Supabase redirects back to
            // fitquest://auth-callback (registered in project.yml) and the SDK
            // exchanges the callback for a session.
            let session = try await client.auth.signInWithOAuth(
                provider: .google,
                redirectTo: SupabaseConfig.redirectURL
            )
            return map(session.user)
        } catch {
            throw Self.mapError(error)
        }
    }

    func signOut() async throws {
        guard let client else { throw AuthError.notConfigured }
        do {
            try await client.auth.signOut()
        } catch {
            throw Self.mapError(error)
        }
    }

    /// Deep-link fallback (e.g. magic links, or OAuth completing via onOpenURL).
    func handleOpenURL(_ url: URL) async -> AuthUser? {
        guard let client, url.scheme == SupabaseConfig.redirectURL.scheme else { return nil }
        guard let session = try? await client.auth.session(from: url) else { return nil }
        return map(session.user)
    }

    // MARK: - Mapping

    /// Supabase `User` → the app's backend-agnostic `AuthUser`.
    private func map(_ u: User) -> AuthUser {
        let provider: AuthProvider =
            u.appMetadata["provider"]?.stringValue == "google" ? .google : .email
        let name = u.userMetadata["full_name"]?.stringValue
            ?? u.userMetadata["name"]?.stringValue
        return AuthUser(id: u.id.uuidString, email: u.email,
                        displayName: name, provider: provider)
    }

    /// Supabase/URLSession errors → the app's `AuthError`.
    private static func mapError(_ error: Error) -> AuthError {
        if error is CancellationError { return .cancelled }
        let text = error.localizedDescription
        if text.localizedCaseInsensitiveContains("cancel") { return .cancelled }
        if text.localizedCaseInsensitiveContains("invalid login credentials") {
            return .invalidCredentials
        }
        return .message(text)
    }
}

#else

/// SDK not linked (e.g. SPM unavailable): compile-safe stub, offline-only.
struct SupabaseAuthBackend: AuthBackend {
    init(config: SupabaseConfig? = SupabaseConfig.current) {}

    func currentUser() async -> AuthUser? { nil }
    func signUp(email: String, password: String) async throws -> AuthUser { throw AuthError.notConfigured }
    func signIn(email: String, password: String) async throws -> AuthUser { throw AuthError.notConfigured }
    func signInWithGoogle() async throws -> AuthUser { throw AuthError.notConfigured }
    func signOut() async throws {}
}

#endif
