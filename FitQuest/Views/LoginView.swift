import SwiftUI

// MARK: - Auth gate

/// Decides what sits at the root of the window:
///   .unknown            → brief System splash while the session restores
///   .signedOut          → LoginView (unless the Player chose offline mode)
///   .signedIn / offline → the app (MainShell)
///
/// "Continue offline" is remembered in AppStorage so the app opens straight
/// into the quest screen on later launches — signing out clears it.
struct AuthGateView: View {
    @Environment(AuthController.self) private var auth
    @AppStorage("auth.continueOffline") private var continueOffline = false

    var body: some View {
        ZStack {
            if continueOffline || auth.isSignedIn {
                MainShell()
                    .transition(.opacity)
            } else if auth.status == .unknown {
                SystemLinkSplash()
                    .transition(.opacity)
            } else {
                LoginView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: auth.isSignedIn)
        .animation(.easeInOut(duration: 0.35), value: continueOffline)
    }
}

/// Shown for the instant between launch and session restore.
private struct SystemLinkSplash: View {
    @State private var titleIn = false

    var body: some View {
        ZStack {
            Sys.voidBackground
            SystemGridTexture().ignoresSafeArea()

            VStack(spacing: 20) {
                Text("⟦ SYSTEM ⟧")
                    .font(Sys.mono(15, weight: .bold))
                    .tracking(8)
                    .foregroundStyle(Sys.accent)
                    .systemGlow(Sys.accent, radius: 8)
                    .opacity(titleIn ? 1 : 0)

                Text("ESTABLISHING LINK…")
                    .font(Sys.mono(11, weight: .semibold))
                    .tracking(3)
                    .foregroundStyle(Sys.textDim)
                    .opacity(titleIn ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) { titleIn = true }
        }
    }
}

// MARK: - Login screen

/// System-style authentication window: email/password with a SIGN IN / SIGN UP
/// toggle, Google OAuth, and an offline escape hatch.
struct LoginView: View {
    @Environment(AuthController.self) private var auth
    @AppStorage("auth.continueOffline") private var continueOffline = false

    private enum Mode: String, CaseIterable {
        case signIn = "SIGN IN"
        case signUp = "SIGN UP"
    }
    private enum Field { case email, password }

    @State private var mode: Mode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var errorText: String?
    @State private var titleIn = false
    @FocusState private var focus: Field?

    var body: some View {
        ZStack {
            Sys.voidBackground
            SystemGridTexture().ignoresSafeArea()
            ParticleField(count: 36).ignoresSafeArea()

            ScrollView {
                VStack(spacing: 26) {
                    Text("⟦ SYSTEM ⟧")
                        .font(Sys.mono(15, weight: .bold))
                        .tracking(8)
                        .foregroundStyle(Sys.accent)
                        .systemGlow(Sys.accent, radius: 8)
                        .opacity(titleIn ? 1 : 0)
                        .offset(y: titleIn ? 0 : -12)
                        .padding(.top, 48)

                    authPanel

                    offlineFooter
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) { titleIn = true }
        }
    }

    // MARK: Panel

    private var authPanel: some View {
        SystemPanel(title: "Authentication") {
            VStack(alignment: .leading, spacing: 18) {
                TypewriterText(
                    text: "Identify yourself, Player.",
                    font: Sys.mono(14),
                    color: Sys.text, accent: Sys.accent
                )

                modeToggle

                inputField("EMAIL", text: $email, field: .email)
                inputField("PASSWORD", text: $password, field: .password, secure: true)

                if let errorText {
                    errorRow(errorText)
                }

                Button(auth.isBusy ? "PROCESSING…" : mode.rawValue) { submit() }
                    .buttonStyle(.system(filled: true))
                    .frame(maxWidth: .infinity)
                    .disabled(auth.isBusy)
                    .opacity(auth.isBusy ? 0.55 : 1)

                orDivider

                Button {
                    signInWithGoogle()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "g.circle")
                            .font(.system(size: 14, weight: .bold))
                        Text("CONTINUE WITH GOOGLE")
                    }
                }
                .buttonStyle(.system())
                .frame(maxWidth: .infinity)
                .disabled(auth.isBusy)
                .opacity(auth.isBusy ? 0.55 : 1)
            }
        }
    }

    /// SIGN IN / SIGN UP segmented toggle, styled after the System tab bar.
    private var modeToggle: some View {
        HStack(spacing: 8) {
            ForEach(Mode.allCases, id: \.rawValue) { m in
                let active = mode == m
                Button {
                    SoundManager.shared.play(.tap)
                    withAnimation(.easeOut(duration: 0.18)) {
                        mode = m
                        errorText = nil
                    }
                } label: {
                    Text(m.rawValue)
                        .font(Sys.mono(11, weight: .bold))
                        .tracking(2)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .foregroundStyle(active ? Color(red: 0.02, green: 0.05, blue: 0.1) : Sys.textDim)
                        .background {
                            let shape = AngularCutRect(cut: 6)
                            ZStack {
                                shape.fill(Sys.accent.opacity(active ? 0.9 : 0.06))
                                shape.stroke(Sys.accent.opacity(active ? 1 : 0.4), lineWidth: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func inputField(_ label: String, text: Binding<String>,
                            field: Field, secure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(Sys.mono(10, weight: .bold))
                .tracking(2)
                .foregroundStyle(Sys.textDim)

            Group {
                if secure {
                    SecureField("", text: text,
                                prompt: Text("••••••••").foregroundColor(Sys.textDim.opacity(0.5)))
                        .textContentType(mode == .signUp ? .newPassword : .password)
                        .submitLabel(.go)
                        .onSubmit { submit() }
                } else {
                    TextField("", text: text,
                              prompt: Text("player@hunter.net").foregroundColor(Sys.textDim.opacity(0.5)))
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                }
            }
            .font(Sys.mono(15, weight: .bold))
            .foregroundStyle(Sys.text)
            .tint(Sys.accent)
            .focused($focus, equals: field)
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background {
                let active = focus == field
                AngularCutRect(cut: 7)
                    .fill(Sys.accent.opacity(0.06))
                    .overlay(AngularCutRect(cut: 7)
                        .stroke(Sys.accent.opacity(active ? 0.9 : 0.4), lineWidth: 1))
            }
        }
    }

    private func errorRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(Sys.accent)
                .systemGlow(Sys.accent, radius: 5)
            Text(text)
                .font(Sys.mono(11, weight: .semibold))
                .foregroundStyle(Sys.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            AngularCutRect(cut: 6)
                .fill(Sys.accent.opacity(0.07))
                .overlay(AngularCutRect(cut: 6).stroke(Sys.accent.opacity(0.5), lineWidth: 1))
        }
        .transition(.opacity)
    }

    private var orDivider: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Sys.accent.opacity(0.25)).frame(height: 1)
            Text("OR")
                .font(Sys.mono(10, weight: .bold))
                .tracking(2)
                .foregroundStyle(Sys.textDim)
            Rectangle().fill(Sys.accent.opacity(0.25)).frame(height: 1)
        }
    }

    private var offlineFooter: some View {
        VStack(spacing: 8) {
            Button {
                SoundManager.shared.play(.confirm)
                withAnimation(.easeInOut(duration: 0.35)) { continueOffline = true }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "antenna.radiowaves.left.and.right.slash")
                        .font(.system(size: 11, weight: .bold))
                    Text("CONTINUE OFFLINE")
                        .font(Sys.mono(11, weight: .bold))
                        .tracking(2)
                }
                .foregroundStyle(Sys.textDim)
                .padding(.vertical, 8)
                .padding(.horizontal, 14)
            }
            .buttonStyle(.plain)

            Text("LOCAL DATA ONLY — NO ACCOUNT REQUIRED")
                .font(Sys.mono(8, weight: .medium))
                .tracking(1)
                .foregroundStyle(Sys.textDim.opacity(0.6))
        }
    }

    // MARK: Actions

    private func submit() {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !password.isEmpty else {
            withAnimation { errorText = "Enter an email and password." }
            return
        }
        focus = nil
        withAnimation { errorText = nil }
        SoundManager.shared.play(.confirm)
        let signUp = mode == .signUp
        Task {
            do {
                if signUp {
                    try await auth.signUp(email: trimmed, password: password)
                } else {
                    try await auth.signIn(email: trimmed, password: password)
                }
            } catch {
                show(error)
            }
        }
    }

    private func signInWithGoogle() {
        withAnimation { errorText = nil }
        SoundManager.shared.play(.confirm)
        Task {
            do {
                try await auth.signInWithGoogle()
            } catch {
                show(error)
            }
        }
    }

    private func show(_ error: Error) {
        if case AuthError.cancelled = error { return }   // user backed out — not an error
        withAnimation { errorText = error.localizedDescription }
    }
}

#Preview {
    LoginView()
        .environment(AuthController(backend: LocalAuthBackend()))
}
