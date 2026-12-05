import SwiftUI

/// iOS 今日情况上报：对齐 Android DailyReportActivity / Harmony dailyReport 的输入与保存。
/// Windows 无 Xcode，未编译验证。
struct DailyReportFormView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var breakfast = ""
    @State private var lunch = ""
    @State private var dinner = ""
    @State private var snacks = ""
    @State private var activity = ""
    @State private var selectedActivities: Set<String> = []
    @State private var duration = 30
    @State private var wellness: Set<String> = []
    @State private var selectedSymptoms: Set<String> = []
    @State private var symptoms = ""
    @State private var severity = "light"
    @State private var mood = ""
    @State private var sleepFeel = ""
    @State private var notes = ""
    @State private var saving = false
    @State private var message: String?
    @State private var errorText: String?

    private let wellnessOptions: [(String, String)] = [
        ("meditation", "冥想"), ("breathing", "呼吸练习"),
        ("foot_soak", "泡脚"), ("stretch", "拉伸")
    ]
    private let activityOptions: [(String, String)] = [
        ("walk", "散步"), ("brisk_walk", "快走"), ("jog", "慢跑"),
        ("tai_chi", "太极"), ("baduanjin", "八段锦"), ("square_dance", "广场舞"),
        ("housework", "家务"), ("cycling", "骑行"), ("stretch", "拉伸")
    ]
    private let symptomOptions: [(String, String)] = [
        ("fatigue", "乏力"), ("dizzy", "头晕"), ("poor_sleep", "睡眠差"),
        ("joint_pain", "关节痛"), ("bloating", "腹胀"), ("cough", "咳嗽"),
        ("palpitations", "心悸"), ("low_mood", "情绪低"), ("other", "其他")
    ]
    private let severityOptions: [(String, String)] = [
        ("light", "轻"), ("moderate", "中"), ("severe", "重")
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "DAILY REPORT", title: "今日情况上报",
                               subtitle: "记录今天的吃、动、身体感觉与睡眠；保存后进入健康档案。")
                    Text("今天 · \(Self.todayString())")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                    mealsCard
                    activityCard
                    wellnessCard
                    symptomsCard
                    moodSleepCard
                    notesCard
                    Button {
                        Task { await save() }
                    } label: {
                        Text(saving ? "保存中…" : "保存今日情况")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(saving)
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if message != nil {
                        NavigationLink { DailyReportView() } label: {
                            Text("查看今日日报")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Tokens.purple)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(Tokens.purpleSoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    if let errorText { Banner(text: errorText) }
                    Text("上报内容仅作康养记录，不替代医生判断。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("今日情况上报")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadExisting() }
    }

    private var mealsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "饮食")
                field("早餐", $breakfast, "如：燕麦粥、鸡蛋")
                field("午餐", $lunch, "如：米饭、青菜、鱼")
                field("晚餐", $dinner, "如：杂粮饭、豆腐")
                field("加餐", $snacks, "如：水果、坚果")
            }
        }
    }

    private var activityCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "活动")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                    ForEach(Array(activityOptions.enumerated()), id: \.offset) { _, item in
                        Button(item.1) {
                            if selectedActivities.contains(item.0) {
                                selectedActivities.remove(item.0)
                            } else {
                                selectedActivities.insert(item.0)
                            }
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(selectedActivities.contains(item.0) ? .white : Tokens.purple)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(selectedActivities.contains(item.0) ? Tokens.purple : Tokens.purpleSoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
                field("其他活动（可不填）", $activity, "如：游泳、爬山")
                Stepper("时长：\(duration) 分钟", value: $duration, in: 0...300, step: 10)
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.ink)
            }
        }
    }

    private var wellnessCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "康养调理")
                HStack(spacing: 8) {
                    ForEach(Array(wellnessOptions.enumerated()), id: \.offset) { _, item in
                        Button {
                            if wellness.contains(item.0) {
                                wellness.remove(item.0)
                            } else {
                                wellness.insert(item.0)
                            }
                        } label: {
                            Text(item.1)
                                .font(.system(size: 12))
                                .foregroundStyle(wellness.contains(item.0) ? .white : Tokens.purple)
                                .padding(.horizontal, 10)
                                .frame(height: 32)
                                .background(wellness.contains(item.0) ? Tokens.purple : Tokens.purpleSoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var symptomsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "身体感觉")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                    ForEach(Array(symptomOptions.enumerated()), id: \.offset) { _, item in
                        Button(item.1) {
                            if selectedSymptoms.contains(item.0) {
                                selectedSymptoms.remove(item.0)
                            } else {
                                selectedSymptoms.insert(item.0)
                            }
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(selectedSymptoms.contains(item.0) ? .white : Tokens.purple)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(selectedSymptoms.contains(item.0) ? Tokens.purple : Tokens.purpleSoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
                field("其他不适（可不填）", $symptoms, "如：反酸、皮疹")
                HStack(spacing: 8) {
                    Text("程度")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                    ForEach(Array(severityOptions.enumerated()), id: \.offset) { _, item in
                        Button(item.1) { severity = item.0 }
                            .font(.system(size: 12))
                            .foregroundStyle(severity == item.0 ? .white : Tokens.purple)
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(severity == item.0 ? Tokens.purple : Tokens.purpleSoft)
                            .clipShape(Capsule())
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var moodSleepCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "心情与睡眠")
                field("今天心情", $mood, "如：平稳、有点焦虑")
                field("睡眠感受", $sleepFeel, "如：入睡慢、醒来仍累")
            }
        }
    }

    private var notesCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "备注")
                TextField("其他想记录的", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
                    .font(.system(size: 13))
                    .padding(10)
                    .background(Tokens.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    private func field(_ title: String, _ text: Binding<String>, _ placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11)).foregroundStyle(Tokens.sub)
            TextField(placeholder, text: text)
                .font(.system(size: 13))
                .padding(10)
                .background(Tokens.card)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func activityValue(_ name: String) -> String? {
        activityOptions.first { $0.0 == name || $0.1 == name }?.0
    }

    private func symptomValue(_ name: String) -> String? {
        symptomOptions.first { $0.0 == name || $0.1 == name }?.0
    }

    @MainActor
    private func loadExisting() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        guard let report = try? await session.api.dailyReportToday(memberId: memberId),
              !report.isEmpty else { return }
        let meals = report.obj("meals")
        breakfast = meals.str("breakfast") ?? breakfast
        lunch = meals.str("lunch") ?? lunch
        dinner = meals.str("dinner") ?? dinner
        snacks = meals.str("snacks") ?? snacks
        if let first = report.listOfDicts("activities").first {
            for item in report.listOfDicts("activities") {
                if let name = item.str("name"), activityValue(name) != nil {
                    selectedActivities.insert(activityValue(name) ?? name)
                } else if let name = item.str("name"), !name.isEmpty {
                    activity = name
                }
            }
            duration = first.integer("duration_min") ?? duration
        }
        if let list = report["wellness"] as? [Any] {
            wellness = Set(list.compactMap { APIClient.string($0) })
        }
        if let first = report.listOfDicts("symptoms").first {
            for item in report.listOfDicts("symptoms") {
                if let name = item.str("name"), symptomValue(name) != nil {
                    selectedSymptoms.insert(symptomValue(name) ?? name)
                } else if let name = item.str("name"), !name.isEmpty {
                    symptoms = name
                }
            }
            let raw = first.str("severity") ?? ""
            severity = raw == "轻" ? "light" : raw == "中" ? "moderate" : raw == "重" ? "severe"
                : (raw.isEmpty ? severity : raw)
        }
        mood = report.str("mood") ?? mood
        sleepFeel = report.str("sleep_feel") ?? sleepFeel
        notes = report.str("notes") ?? notes
    }

    @MainActor
    private func save() async {
        guard let memberId = session.memberId, !memberId.isEmpty else {
            errorText = "未登录或未选择成员"
            return
        }
        saving = true
        errorText = nil
        message = nil
        defer { saving = false }
        let meals: [String: Any] = [
            "breakfast": breakfast.trimmingCharacters(in: .whitespaces),
            "lunch": lunch.trimmingCharacters(in: .whitespaces),
            "dinner": dinner.trimmingCharacters(in: .whitespaces),
            "snacks": snacks.trimmingCharacters(in: .whitespaces)
        ]
        var activities: [[String: Any]] = selectedActivities.sorted().map {
            ["name": $0, "duration_min": duration]
        }
        if !activity.trimmingCharacters(in: .whitespaces).isEmpty {
            activities.append(["name": activity, "duration_min": duration])
        }
        var symptomList: [[String: Any]] = selectedSymptoms.sorted().map {
            ["name": $0, "severity": severity]
        }
        if !symptoms.trimmingCharacters(in: .whitespaces).isEmpty {
            symptomList.append(["name": symptoms, "severity": severity])
        }
        let body: [String: Any] = [
            "report_date": Self.todayString(),
            "meals": meals,
            "activities": activities,
            "wellness": Array(wellness),
            "symptoms": symptomList,
            "mood": mood,
            "sleep_feel": sleepFeel,
            "notes": notes,
            "source": "manual"
        ]
        do {
            _ = try await APIClient.payload(
                "/api/v1/records/members/\(memberId)/daily-reports",
                method: "POST",
                body: body,
                token: session.token,
                language: session.language
            )
            message = "今日情况已保存"
        } catch {
            errorText = error.localizedDescription
        }
    }

    private static func todayString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}
