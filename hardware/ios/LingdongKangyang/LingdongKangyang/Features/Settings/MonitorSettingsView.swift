import SwiftUI

struct MonitorSettingsView: View {
    @EnvironmentObject private var session: SessionStore

    @AppStorage("monitor.sedentary") private var sedentaryEnabled = true
    @AppStorage("monitor.sedentary_voice") private var sedentaryVoice = true
    @AppStorage("monitor.daily_brief") private var dailyBriefEnabled = true
    @AppStorage("monitor.alerts") private var alertsEnabled = true

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("后台监测")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text("久坐提醒、每日问候与预警开关。iOS 后台限制严格：仅在 App 前台运行时计时，不做常驻后台监听。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    HeroCard {
                        VStack(spacing: 0) {
                            toggleRow("久坐提醒", "08:00–21:30 连续 60 分钟无活动提醒", isOn: $sedentaryEnabled)
                            Divider().background(Tokens.border)
                            toggleRow("久坐语音播报", "提醒时朗读提示语", isOn: $sedentaryVoice)
                            Divider().background(Tokens.border)
                            toggleRow("每日问候", "打开 App 时播报今日摘要", isOn: $dailyBriefEnabled)
                            Divider().background(Tokens.border)
                            toggleRow("健康预警通知", "高风险报告与异常指标提醒", isOn: $alertsEnabled)
                        }
                    }

                    Banner(text: "以上开关当前只保存在本机；与安卓/鸿蒙的服务端同步（后台监测设置接口）尚未接入，切换设备不会带走。", tone: Tokens.hermes)
                    if !session.isLoggedIn {
                        Banner(text: "登录后才会同步健康数据")
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("后台监测")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func toggleRow(_ title: String, _ subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 15)).foregroundStyle(Tokens.ink)
                Text(subtitle).font(.system(size: 11)).foregroundStyle(Tokens.sub)
            }
            Spacer()
            Toggle("", isOn: isOn).labelsHidden().tint(Tokens.purple)
        }
        .padding(.vertical, 12)
    }
}
