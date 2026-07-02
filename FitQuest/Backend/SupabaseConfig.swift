import Foundation

/// Supabase project credentials, loaded at launch from `Secrets.plist`
/// (gitignored — copy `Secrets.example.plist` → `Secrets.plist` and fill in
/// your project's URL + anon key, then rebuild).
///
/// If the file is missing or still contains placeholders, `current` is nil and
/// the app runs fully offline: the login screen surfaces `.notConfigured` for
/// online actions and "CONTINUE OFFLINE" remains available.
struct SupabaseConfig {
    let url: URL
    let anonKey: String

    /// Redirect target for OAuth (registered as a URL scheme in project.yml).
    static let redirectURL = URL(string: "fitquest://auth-callback")!

    static let current: SupabaseConfig? = load()

    private static func load() -> SupabaseConfig? {
        guard
            let fileURL = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
            let data = try? Data(contentsOf: fileURL),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            let urlString = plist["SUPABASE_URL"] as? String,
            let anonKey = plist["SUPABASE_ANON_KEY"] as? String
        else { return nil }

        // Treat untouched placeholders as "not configured".
        guard
            !urlString.contains("YOUR-PROJECT"),
            !anonKey.contains("YOUR-ANON-KEY"),
            !anonKey.isEmpty,
            let url = URL(string: urlString),
            url.scheme == "https"
        else { return nil }

        return SupabaseConfig(url: url, anonKey: anonKey)
    }
}
