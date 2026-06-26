import Foundation

// To go live:
//   1. Add the package "supabase-community/supabase-swift" via Swift Package Manager.
//   2. `import Supabase` below, and create the client with your project URL + anon key.
//   3. Replace each `throw AuthError.notConfigured` with the call shown in the comment.
//   4. In FitQuestApp, swap `LocalAuthBackend()` → `SupabaseAuthBackend(url:anonKey:)`.
// Nothing else in the app changes — everything talks to `AuthBackend`/`AuthController`.

/// Supabase-backed auth. Stubbed until the SDK is added (so it compiles now).
struct SupabaseAuthBackend: AuthBackend {
    let url: URL
    let anonKey: String

    // private let client: SupabaseClient
    // init(url: URL, anonKey: String) {
    //     self.url = url; self.anonKey = anonKey
    //     client = SupabaseClient(supabaseURL: url, supabaseKey: anonKey)
    // }

    func currentUser() async -> AuthUser? {
        // let session = try? await client.auth.session
        // return session.map { map($0.user) }
        nil
    }

    func signUp(email: String, password: String) async throws -> AuthUser {
        // let res = try await client.auth.signUp(email: email, password: password)
        // return map(res.user)
        throw AuthError.notConfigured
    }

    func signIn(email: String, password: String) async throws -> AuthUser {
        // let session = try await client.auth.signIn(email: email, password: password)
        // return map(session.user)
        throw AuthError.notConfigured
    }

    func signInWithGoogle() async throws -> AuthUser {
        // OAuth via ASWebAuthenticationSession; Supabase handles the redirect.
        // let session = try await client.auth.signInWithOAuth(provider: .google)
        // return map(session.user)
        throw AuthError.notConfigured
    }

    func signOut() async throws {
        // try await client.auth.signOut()
        throw AuthError.notConfigured
    }

    // Map Supabase's User → the app's AuthUser.
    // private func map(_ u: Auth.User) -> AuthUser {
    //     AuthUser(id: u.id.uuidString, email: u.email,
    //              displayName: u.userMetadata["full_name"]?.stringValue,
    //              provider: u.appMetadata["provider"]?.stringValue == "google" ? .google : .email)
    // }
}
