import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var gender = "female"
    @State private var birthDate = Date(timeIntervalSince1970: 631_152_000)
    @State private var height = ""
    @State private var weight = ""
    @State private var city = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("完善健康档案")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text("只收集康养必需信息：称呼、性别、出生日期、身高体重、城市。可随时补充或修改。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    HeroCard {
                        VStack(alignment: .leading, spacing: 12) {
                            InputField(placeholder: "称呼（如：王阿姨）", text: $name)
                            Picker("性别", selection: $gender) {
                                Text("女").tag("female")
                                Text("男").tag("male")
                                Text("其他").tag("other")
                            }
                            .pickerStyle(.segmented)
                            DatePicker("出生日期", selection: $birthDate, displayedComponents: .date)
                                .font(.system(size: 14))
                            HStack(spacing: 10) {
                                InputField(placeholder: "身高 cm", text: $height)
                                InputField(placeholder: "体重 kg", text: $weight)
                            }
                            InputField(placeholder: "城市（可选）", text: $city)
                            if let errorText { Banner(text: errorText) }
                            if let message { Banner(text: message, tone: Tokens.green) }
                            PrimaryButton(title: loading ? "保存中…" : "保存档案", enabled: !loading && !name.isEmpty) {
                                submit()
                            }
                        }
                    }
                    Text("档案用于生成个性化康养建议；不采集身份证号、住址等无关信息。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle("建档")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submit() {
        errorText = nil
        message = nil
        loading = true
        Task {
            defer { loading = false }
            var personal: [String: Any] = [
                "name": name,
                "gender": gender,
                "birth_date": Self.dateString(birthDate)
            ]
            if !height.isEmpty { personal["height_cm"] = height }
            if !weight.isEmpty { personal["weight_kg"] = weight }
            if !city.isEmpty { personal["city"] = city }
            do {
                _ = try await APIClient.payload(
                    "/api/v1/onboarding/complete",
                    method: "POST",
                    body: [
                        "creation_mode": "personal",
                        "personal": personal,
                        "medical_history": [],
                        "checkups": [],
                        "cases": []
                    ],
                    token: session.token,
                    language: session.language
                )
                await session.refreshMember()
                message = "档案已保存"
                dismiss()
            } catch {
                errorText = error.localizedDescription
            }
        }
    }

    private static func dateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
