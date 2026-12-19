import SwiftUI

struct LoginView: View {
    enum Method: String, CaseIterable {
        case sms = "验证码"
        case password = "密码"
        case email = "邮箱"
    }

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var method: Method = .sms
    @State private var login = Live<LoginState>(BMKit.login)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Icon(.user, size: 56)
                        .foregroundStyle(Color.brand.gradient)
                        .padding(.top, 8)
                    Text("登录网易云音乐")
                        .font(.title2.weight(.bold))
                    Picker("登录方式", selection: $method) {
                        ForEach(Method.allCases, id: \.self) { method in
                            Text(method.rawValue).tag(method)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("login.methods")
                    switch method {
                    case .sms: SmsLogin(state: login.value)
                    case .password: PasswordLogin(state: login.value, email: false)
                    case .email: PasswordLogin(state: login.value, email: true)
                    }
                    if let problem = login.value?.problem, !problem.isEmpty {
                        Label(problem, lucide: .warning)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("login.problem")
                    }
                }
                .padding(24)
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity)
            }
            .pageBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                    .accessibilityIdentifier("login.close")
                }
            }
        }
        .onChange(of: method) { _, _ in
            BMKit.clearLoginProblem()
        }
        .onChange(of: app.signedIn) { _, signedIn in
            if signedIn {
                app.say("登录成功")
                dismiss()
            }
        }
        .task {
            await login.follow()
        }
        .onDisappear {
            BMKit.clearLoginProblem()
        }
    }
}

private struct SmsLogin: View {
    let state: LoginState?
    @State private var phone = ""
    @State private var code = ""

    var body: some View {
        VStack(spacing: 14) {
            Field(icon: .smartphone, prompt: "手机号", text: $phone, keyboard: .phonePad, identifier: "login.phone")
            HStack(spacing: 10) {
                Field(icon: .keyRound, prompt: "验证码", text: $code, keyboard: .numberPad, identifier: "login.code")
                    .textContentType(.oneTimeCode)
                Button {
                    BMKit.sendSms(phone)
                } label: {
                    Text(sendTitle)
                        .font(.subheadline.monospacedDigit())
                        .frame(minWidth: 96)
                }
                .buttonStyle(.pill)
                .disabled(phone.count < 11 || (state?.sending ?? false) || (state?.cooldown ?? 0) > 0)
            }
            SubmitButton(title: "登录", busy: state?.busy ?? false, enabled: phone.count >= 11 && code.count >= 4) {
                BMKit.login(withPhone: phone, captcha: code)
            }
        }
    }

    private var sendTitle: String {
        if let cooldown = state?.cooldown, cooldown > 0 {
            return "\(cooldown) 秒"
        }
        return state?.sending == true ? "发送中…" : "获取验证码"
    }
}

private struct PasswordLogin: View {
    let state: LoginState?
    let email: Bool
    @State private var account = ""
    @State private var password = ""

    var body: some View {
        VStack(spacing: 14) {
            Field(icon: email ? .mail : .smartphone, prompt: email ? "网易邮箱" : "手机号", text: $account,
                  keyboard: email ? .emailAddress : .phonePad, identifier: "login.account")
                .textContentType(email ? .emailAddress : .telephoneNumber)
            Field(icon: .lock, prompt: "密码", text: $password, secure: true, identifier: "login.password")
                .textContentType(.password)
            SubmitButton(title: "登录", busy: state?.busy ?? false, enabled: !account.isEmpty && !password.isEmpty) {
                if email {
                    BMKit.login(withEmail: account, password: password)
                } else {
                    BMKit.login(withPhone: account, password: password)
                }
            }
            Text("网易云已限制部分账号使用密码登录，如登录失败请改用验证码。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

private struct Field: View {
    @Environment(\.theme) private var theme
    let icon: Lucide
    let prompt: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var secure = false
    var identifier = ""

    var body: some View {
        HStack(spacing: 10) {
            Icon(icon, size: 18)
                .foregroundStyle(.secondary)
                .frame(width: 22)
                .accessibilityHidden(true)
            Group {
                if secure {
                    SecureField(prompt, text: $text)
                } else {
                    TextField(prompt, text: $text)
                        .keyboardType(keyboard)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier(identifier)
        }
        .padding(14)
        .background(theme.surfaceSunken, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct SubmitButton: View {
    let title: String
    let busy: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if busy {
                    ProgressView().tint(.white)
                } else {
                    Text(title).font(.headline)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!enabled || busy)
        .accessibilityIdentifier("login.submit")
    }
}
