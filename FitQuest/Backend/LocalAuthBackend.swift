import Foundation

/// Offline stand-in for development — keeps a "current user" in UserDefaults so
/// the sign-in UI and session restore work without a server.
///
/// ⚠️ Not secure and not real auth: it does NOT verify passwords. It only exists
/// so the app runs before Supabase is wired in. Real credential handling is the
/// backend's job (see `SupabaseAuthBackend`).
struct LocalAuthBackend: AuthBackend {
    private let key = "local.auth.currentUser"
    private var defaults: UserDefaults { .standard }

    func currentUser() async -> AuthUser? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(AuthUser.self, from: data)
    }

    func signUp(email: String, password: String) async throws -> AuthUser {
        try await signIn(email: email, password: password)
    }

    func signIn(email: String, password: String) async throws -> AuthUser {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { throw AuthError.invalidCredentials }
        let user = AuthUser(
            id: "local-" + trimmed.lowercased(),
            email: trimmed,
            displayName: trimmed.split(separator: "@").first.map(String.init),
            provider: .email
        )
        persist(user)
        return user
    }

    func signInWithGoogle() async throws -> AuthUser {
        let user = AuthUser(id: "local-google", email: "you@gmail.com",
                            displayName: "Google User", provider: .google)
        persist(user)
        return user
    }

    func signOut() async throws {
        defaults.removeObject(forKey: key)
    }

    private func persist(_ user: AuthUser) {
        if let data = try? JSONEncoder().encode(user) { defaults.set(data, forKey: key) }
    }
}
