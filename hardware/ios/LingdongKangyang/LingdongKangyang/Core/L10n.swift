import Foundation

/// 10 语言本地化表（与 Android 的 11 个 values 目录、Harmony 的 10 语言 key 对齐）。
/// 采用代码内字典而不是 .xcstrings，便于与 Android/Harmony 的 key 语义逐条比对；
/// 未覆盖的文案仍显示中文兜底，覆盖进度见 docs/ios-parity-progress.md。
enum L10n {
    static let languages = ["zh-CN", "en", "th", "vi", "id", "ms", "fil", "km", "lo", "my"]

    static func t(_ key: String, _ language: String) -> String {
        let lang = languages.contains(language) ? language : "zh-CN"
        if let text = table[key]?[lang] { return text }
        return table[key]?["zh-CN"] ?? key
    }

    private static let table: [String: [String: String]] = [
        "tab.today": [
            "zh-CN": "今日", "en": "Today", "th": "วันนี้", "vi": "Hôm nay", "id": "Hari ini",
            "ms": "Hari ini", "fil": "Ngayon", "km": "ថ្ងៃនេះ", "lo": "ມື້ນີ້", "my": "ယနေ့"
        ],
        "tab.chat": [
            "zh-CN": "问询", "en": "Ask", "th": "สอบถาม", "vi": "Hỏi", "id": "Tanya",
            "ms": "Tanya", "fil": "Tanong", "km": "សួរ", "lo": "ຖາມ", "my": "မေးမြန်း"
        ],
        "tab.archive": [
            "zh-CN": "档案", "en": "Records", "th": "บันทึก", "vi": "Hồ sơ", "id": "Catatan",
            "ms": "Rekod", "fil": "Rekord", "km": "កំណត់ត្រា", "lo": "ບັນທຶກ", "my": "မှတ်တမ်း"
        ],
        "tab.profile": [
            "zh-CN": "我的", "en": "Me", "th": "ของฉัน", "vi": "Của tôi", "id": "Saya",
            "ms": "Saya", "fil": "Ako", "km": "ខ្ញុំ", "lo": "ຂອງຂ້ອຍ", "my": "ကျွန်ုပ်"
        ],
        "home.title": [
            "zh-CN": "今日", "en": "Today", "th": "วันนี้", "vi": "Hôm nay", "id": "Hari ini",
            "ms": "Hari ini", "fil": "Ngayon", "km": "ថ្ងៃនេះ", "lo": "ມື້ນີ້", "my": "ယနေ့"
        ],
        "home.metrics": [
            "zh-CN": "健康数据", "en": "Health data", "th": "ข้อมูลสุขภาพ", "vi": "Dữ liệu sức khỏe",
            "id": "Data kesehatan", "ms": "Data kesihatan", "fil": "Data ng kalusugan",
            "km": "ទិន្នន័យសុខភាព", "lo": "ຂໍ້ມູນສຸຂະພາບ", "my": "ကျန်းမာရေးအချက်အလက်"
        ],
        "home.actions": [
            "zh-CN": "AI 今日行动", "en": "Today's AI actions", "th": "การปฏิบัติวันนี้โดย AI",
            "vi": "Hành động hôm nay từ AI", "id": "Tindakan AI hari ini", "ms": "Tindakan AI hari ini",
            "fil": "Aksyon ng AI ngayon", "km": "សកម្មភាព AI ថ្ងៃនេះ",
            "lo": "ການກະທຳ AI ມື້ນີ້", "my": "ယနေ့ AI လုပ်ဆောင်ချက်များ"
        ],
        "common.loading": [
            "zh-CN": "加载中…", "en": "Loading…", "th": "กำลังโหลด…", "vi": "Đang tải…", "id": "Memuat…",
            "ms": "Memuatkan…", "fil": "Naglo-load…", "km": "កំពុងផ្ទុក…", "lo": "ກຳລັງໂຫລດ…", "my": "တင်နေသည်…"
        ],
        "common.empty": [
            "zh-CN": "暂无数据", "en": "No data", "th": "ไม่มีข้อมูล", "vi": "Chưa có dữ liệu",
            "id": "Belum ada data", "ms": "Tiada data", "fil": "Walang data",
            "km": "គ្មានទិន្នន័យ", "lo": "ບໍ່ມີຂໍ້ມູນ", "my": "အချက်အလက်မရှိ"
        ],
        "common.disclaimer": [
            "zh-CN": "仅作康养参考，不替代医生诊断",
            "en": "For wellness reference only, not a diagnosis",
            "th": "เพื่ออ้างอิงด้านสุขภาพเท่านั้น ไม่ใช่การวินิจฉัย",
            "vi": "Chỉ để tham khảo sức khỏe, không phải chẩn đoán",
            "id": "Hanya referensi kesehatan, bukan diagnosis",
            "ms": "Rujukan kesihatan sahaja, bukan diagnosis",
            "fil": "Para sa sanggunian lamang, hindi diagnosis",
            "km": "សម្រាប់ជាឯកសារយោងសុខភាពតែប៉ុណ្ណោះ",
            "lo": "ເພື່ອອ້າງອີງດ້ານສຸຂະພາບເທົ່ານັ້ນ",
            "my": "ကျန်းမာရေးအတွက် ရည်ညွှန်းသာဖြစ်သည်"
        ],
        "login.submit": [
            "zh-CN": "登录", "en": "Sign in", "th": "เข้าสู่ระบบ", "vi": "Đăng nhập", "id": "Masuk",
            "ms": "Masuk", "fil": "Mag-sign in", "km": "ចូល", "lo": "ເຂົ້າສູ່ລະບົບ", "my": "ဝင်ရောက်"
        ],
        "common.retry": [
            "zh-CN": "重试", "en": "Retry", "th": "ลองใหม่", "vi": "Thử lại", "id": "Coba lagi",
            "ms": "Cuba lagi", "fil": "Subukan muli", "km": "ព្យាយាមម្តងទៀត", "lo": "ລອງໃໝ່", "my": "ထပ်စမ်းပါ"
        ],
        "chat.intro.title": [
            "zh-CN": "AI 康养师", "en": "AI wellness coach", "th": "ผู้ดูแลสุขภาพ AI",
            "vi": "HLV AI", "id": "Pelatih AI", "ms": "Jurulatih AI", "fil": "AI coach",
            "km": "អ្នកណែនាំ AI", "lo": "ຄູຝຶກ AI", "my": "AI ကျန်းမာရေးလမ်းညွှန်"
        ],
        "archive.title": [
            "zh-CN": "档案", "en": "Records", "th": "บันทึก", "vi": "Hồ sơ", "id": "Catatan",
            "ms": "Rekod", "fil": "Rekord", "km": "កំណត់ត្រា", "lo": "ບັນທຶກ", "my": "မှတ်တမ်း"
        ],
        "profile.title": [
            "zh-CN": "我的", "en": "Me", "th": "ของฉัน", "vi": "Của tôi", "id": "Saya",
            "ms": "Saya", "fil": "Ako", "km": "ខ្ញុំ", "lo": "ຂອງຂ້ອຍ", "my": "ကျွန်ုပ်"
        ],
        "login.subtitle": [
            "zh-CN": "AI 康养师 · 语音陪伴与健康档案",
            "en": "AI wellness coach · voice companion & health records",
            "th": "ผู้ดูแลสุขภาพ AI · เพื่อนเสียงและบันทึกสุขภาพ",
            "vi": "HLV AI · đồng hành giọng nói và hồ sơ sức khỏe",
            "id": "Pelatih AI · pendamping suara & catatan kesehatan",
            "ms": "Jurulatih AI · pendamping suara & rekod kesihatan",
            "fil": "AI coach · voice companion at health records",
            "km": "អ្នកណែនាំ AI · ដៃគូសំឡេង និងកំណត់ត្រាសុខភាព",
            "lo": "ຄູຝຶກ AI · ເພື່ອນສຽງ ແລະ ບັນທຶກສຸຂະພາບ",
            "my": "AI ကျန်းမာရေးလမ်းညွှန် · အသံဖော်နှင့် ကျန်းမာရေးမှတ်တမ်း"
        ],
        "login.register": [
            "zh-CN": "还没有账号？去注册", "en": "No account? Sign up", "th": "ไม่มีบัญชี? สมัคร",
            "vi": "Chưa có tài khoản? Đăng ký", "id": "Belum punya akun? Daftar",
            "ms": "Tiada akaun? Daftar", "fil": "Walang account? Mag-sign up",
            "km": "មិនមានគណនី? ចុះឈ្មោះ", "lo": "ບໍ່ມີບັນຊີ? ລົງທະບຽນ", "my": "အကောင့်မရှိဘူးလား? စာရင်းသွင်း"
        ],
        "voice.start": [
            "zh-CN": "开始语音对话", "en": "Start voice chat", "th": "เริ่มสนทนาด้วยเสียง",
            "vi": "Bắt đầu trò chuyện bằng giọng nói", "id": "Mulai obrolan suara",
            "ms": "Mula sembang suara", "fil": "Simulan ang voice chat",
            "km": "ចាប់ផ្តើមសន្ទនាដោយសំឡេង", "lo": "ເລີ່ມສົນທະນາດ້ວຍສຽງ", "my": "အသံဖြင့် စကားပြောစတင်"
        ]
    ]
}
