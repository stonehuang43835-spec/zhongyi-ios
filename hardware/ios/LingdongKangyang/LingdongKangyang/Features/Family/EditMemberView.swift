import SwiftUI

/// 2026-12-13（IDENT-003）成员个人信息编辑页（iOS）。
///
/// **补齐 Android `RecordsCenterActivity.showEditMemberDialog` 的能力差距**：
/// iOS 此前只有读档案（`dossier` / `archive` / `timeline`），没有成员编辑入口。
///
/// 字段与 Android / HarmonyOS 逐项对齐：
///   姓名 · 与我的关系 · 性别 · 生日 · 手机号
///   **身份证号（18 位 + 校验码本地校验，已绑定显示脱敏值）**
///   **国籍** · **常驻地城市**
///
/// 设计要点：
/// - 身份证号是身份的**唯一主键**（手机号可变、身份证不变），
///   换手机号时只要身份证一致就仍是同一人的数据（后端 IDENT-001 规则）。
/// - 身份证只回填**脱敏值**，服务端不存明文；用户点「修改」才解锁重填。
/// - 保存成功后回调 `onSaved`，由调用方刷新档案。
struct EditMemberView: View {
    let memberId: String
    /// 当前成员数据（来自 `dossier` 的 `member` 字典）。
    let member: [String: Any]
    /// 保存成功回调。
    var onSaved: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var relation: String = "self"
    @State private var gender: String = "unknown"
    @State private var birthDate: String = ""
    @State private var phone: String = ""
    @State private var idNo: String = ""
    @State private var idNoMasked: String = ""
    @State private var idNoBound: Bool = false
    @State private var nationality: String = "CN"
    @State private var city: String = ""
    @State private var errorText: String = ""
    @State private var saving: Bool = false

    private let relationOptions: [(v: String, label: String)] = [
        ("self", "本人"), ("spouse", "配偶"), ("child", "子女"),
        ("parent", "父母"), ("other", "其他")
    ]
    private let genderOptions: [(v: String, label: String)] = [
        ("male", "男"), ("female", "女"), ("other", "其他"), ("unknown", "未知")
    ]
    private let citySuggestions = ["东莞", "广州", "深圳", "北京", "上海", "杭州"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("成员姓名（必填）", text: $name)
                }

                Section("与我的关系") {
                    Picker("关系", selection: $relation) {
                        ForEach(relationOptions, id: \.v) { opt in
                            Text(opt.label).tag(opt.v)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("性别") {
                    Picker("性别", selection: $gender) {
                        ForEach(genderOptions, id: \.v) { opt in
                            Text(opt.label).tag(opt.v)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    // 生日：ISO 字符串，交给系统日期输入
                    TextField("生日（yyyy-MM-dd，可留空）", text: $birthDate)
                        .keyboardType(.numbersAndPunctuation)
                    TextField("手机号（可留空）", text: $phone)
                        .keyboardType(.phonePad)
                }

                // MARK: - 身份证号（身份唯一标识）
                Section {
                    if idNoBound {
                        HStack {
                            Text("身份证号")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(idNoMasked.isEmpty ? "已绑定" : idNoMasked)
                                .monospaced()
                            Button("修改") {
                                idNoBound = false
                                idNo = ""
                            }
                            .font(.footnote)
                        }
                    } else {
                        TextField("18 位身份证号（最后一位可为 X）", text: $idNo)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                    }
                } header: {
                    Text("身份证号（身份唯一标识）")
                } footer: {
                    Text("身份证号只用于身份识别，服务端加密存储脱敏值，不保存明文。")
                }

                // MARK: - 国籍
                Section("国籍") {
                    Picker("国籍", selection: $nationality) {
                        ForEach(IdNoValidator.nationalityOptions, id: \.code) { opt in
                            Text(opt.label).tag(opt.code)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // MARK: - 常驻地城市
                Section("常驻地城市") {
                    TextField("常驻地城市（可留空）", text: $city)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(citySuggestions, id: \.self) { c in
                                Button(c) { city = c }
                                    .font(.footnote)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(city == c ? Color.accentColor.opacity(0.18)
                                                : Color.secondary.opacity(0.10))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                if !errorText.isEmpty {
                    Section {
                        Text(errorText).foregroundStyle(.red).font(.footnote)
                    }
                }
            }
            .navigationTitle("编辑成员信息")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "保存中…" : "保存") { Task { await save() } }
                        .disabled(saving)
                }
            }
            .onAppear(perform: loadFromMember)
        }
    }

    private func loadFromMember() {
        name = member.str("name") ?? ""
        let rel = member.str("relation") ?? ""
        relation = rel.isEmpty ? "other" : rel
        let g = member.str("gender") ?? ""
        gender = g.isEmpty ? "unknown" : g
        birthDate = member.str("birth_date") ?? ""
        phone = member.str("phone") ?? ""
        idNoMasked = member.str("id_no_masked") ?? ""
        // 后端 `serialize_member` 输出 id_no_bound；兼容旧数据用 masked 判断
        if let bound = member["id_no_bound"] as? Bool {
            idNoBound = bound
        } else {
            idNoBound = !idNoMasked.isEmpty
        }
        nationality = member.str("nationality") ?? "CN"
        city = member.str("city") ?? ""
    }

    private func save() async {
        errorText = ""
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorText = "请填写成员姓名"
            return
        }
        // 身份证号先本地校验，不合法就地拦下
        var idNoToSend: String? = nil
        if !idNoBound {
            let candidate = idNo.trimmingCharacters(in: .whitespacesAndNewlines)
            if !candidate.isEmpty {
                if let err = IdNoValidator.validate(candidate) {
                    errorText = err
                    return
                }
                idNoToSend = candidate.uppercased()
            }
        }
        saving = true
        defer { saving = false }

        let token = SessionStore.shared.token ?? ""
        let api = HealthAPI(token: token, language: SessionStore.shared.language)
        do {
            _ = try await api.updateMember(
                memberId: memberId,
                name: trimmedName,
                relation: relation,
                gender: gender,
                birthDate: birthDate.isEmpty ? nil : birthDate,
                phone: phone,
                bloodType: nil,
                idNo: idNoToSend,
                nationality: nationality,
                city: city
            )
            // 身份证解析出的生日/性别由服务端补齐，这里不再二次写档案
            onSaved()
            dismiss()
        } catch {
            errorText = (error as NSError).localizedDescription
        }
    }
}
