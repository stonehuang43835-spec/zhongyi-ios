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
        "common.send": [
            "zh-CN": "发送", "en": "Send", "th": "ส่ง", "vi": "Gửi", "id": "Kirim",
            "ms": "Hantar", "fil": "Ipadala", "km": "ផ្ញើ", "lo": "ສົ່ງ", "my": "ပို့"
        ],
        "chat.placeholder": [
            "zh-CN": "说说你哪里不舒服，或想问什么…",
            "en": "Tell me what bothers you, or ask anything…",
            "th": "บอกอาการหรือถามได้เลย…",
            "vi": "Hãy nói bạn thấy khó chịu ở đâu…",
            "id": "Ceritakan keluhanmu…",
            "ms": "Ceritakan masalah anda…",
            "fil": "Sabihin ang nararamdaman mo…",
            "km": "ប្រាប់ខ្ញុំពីអាការៈរបស់អ្នក…",
            "lo": "ບອກອາການຂອງທ່ານ…",
            "my": "သင့်ခံစားချက်ကို ပြောပါ…"
        ],
        "home.quick": [
            "zh-CN": "常用", "en": "Shortcuts", "th": "ทางลัด", "vi": "Lối tắt", "id": "Pintasan",
            "ms": "Pintasan", "fil": "Shortcut", "km": "ផ្លូវកាត់", "lo": "ທາງລັດ", "my": "အတိုချုံး"
        ],
        "home.updated": [
            "zh-CN": "更新于", "en": "Updated", "th": "อัปเดต", "vi": "Cập nhật", "id": "Diperbarui",
            "ms": "Dikemas kini", "fil": "Na-update", "km": "បានធ្វើបច្ចុប្បន្នភាព", "lo": "ອັບເດດ", "my": "မွမ်းမံ"
        ],
        "archive.overview": [
            "zh-CN": "健康概览", "en": "Health overview", "th": "ภาพรวมสุขภาพ", "vi": "Tổng quan sức khỏe",
            "id": "Ringkasan kesehatan", "ms": "Gambaran kesihatan", "fil": "Pangkalahatang kalusugan",
            "km": "ទិដ្ឋភាពសុខភាព", "lo": "ພາບລວມສຸຂະພາບ", "my": "ကျန်းမာရေး ခြုံငုံ"
        ],
        "archive.viewHealth": [
            "zh-CN": "查看健康状态与 AI 解读", "en": "View status and AI notes",
            "th": "ดูสถานะและคำอธิบาย AI", "vi": "Xem trạng thái và AI",
            "id": "Lihat status & AI", "ms": "Lihat status & AI", "fil": "Tingnan ang status at AI",
            "km": "មើលស្ថានភាព និង AI", "lo": "ເບິ່ງສະຖານະ ແລະ AI", "my": "အခြေအနေနှင့် AI ကြည့်ရန်"
        ],
        "status.done": [
            "zh-CN": "已实现", "en": "Done", "th": "เสร็จแล้ว", "vi": "Đã có", "id": "Sudah ada",
            "ms": "Sudah ada", "fil": "Tapos na", "km": "រួចរាល់", "lo": "ສຳເລັດ", "my": "ပြီးစီး"
        ],
        "status.pending": [
            "zh-CN": "待接入", "en": "Pending", "th": "รอเชื่อมต่อ", "vi": "Chờ kết nối", "id": "Menyusul",
            "ms": "Belum", "fil": "Susunod", "km": "រង់ចាំ", "lo": "ລໍຖ້າ", "my": "စောင့်ဆိုင်း"
        ],
        "membership.title": [
            "zh-CN": "会员中心", "en": "Membership", "th": "ศูนย์สมาชิก", "vi": "Trung tâm hội viên",
            "id": "Pusat keanggotaan", "ms": "Pusat keahlian", "fil": "Sentro ng miyembro",
            "km": "មជ្ឈមណ្ឌលសមាជិក", "lo": "ສູນສະມາຊິກ", "my": "အဖွဲ့ဝင်စင်တာ"
        ],
        "family.title": [
            "zh-CN": "我的家庭", "en": "My household", "th": "ครัวเรือนของฉัน", "vi": "Hộ gia đình của tôi",
            "id": "Rumah tangga saya", "ms": "Isi rumah saya", "fil": "Sambahayan ko",
            "km": "គ្រួសាររបស់ខ្ញុំ", "lo": "ຄອບຄົວຂອງຂ້ອຍ", "my": "ကျွန်ုပ်၏အိမ်ထောင်စု"
        ],
        "records.title": [
            "zh-CN": "记录中心", "en": "Records", "th": "ศูนย์บันทึก", "vi": "Trung tâm hồ sơ",
            "id": "Pusat catatan", "ms": "Pusat rekod", "fil": "Sentro ng rekord",
            "km": "មជ្ឈមណ្ឌលកំណត់ត្រា", "lo": "ສູນບັນທຶກ", "my": "မှတ်တမ်းစင်တာ"
        ],
        "guidance.title": [
            "zh-CN": "今日康养准则", "en": "Today's care guide", "th": "แนวทางดูแลวันนี้",
            "vi": "Hướng dẫn chăm sóc hôm nay", "id": "Panduan perawatan hari ini",
            "ms": "Panduan penjagaan hari ini", "fil": "Gabay sa pangangalaga ngayon",
            "km": "ការណែនាំថែទាំថ្ងៃនេះ", "lo": "ຄຳແນະນຳດູແລມື້ນີ້", "my": "ယနေ့စောင့်ရှောက်ရေးလမ်းညွှန်"
        ],
        "health.title": [
            "zh-CN": "健康状态", "en": "Health status", "th": "สถานะสุขภาพ", "vi": "Trạng thái sức khỏe",
            "id": "Status kesehatan", "ms": "Status kesihatan", "fil": "Kalagayan ng kalusugan",
            "km": "ស្ថានភាពសុខភាព", "lo": "ສະຖານະສຸຂະພາບ", "my": "ကျန်းမာရေးအခြေအနေ"
        ],
        "tongue.title": [
            "zh-CN": "舌象观察", "en": "Tongue observation", "th": "การสังเกตลิ้น", "vi": "Quan sát lưỡi",
            "id": "Pengamatan lidah", "ms": "Pemerhatian lidah", "fil": "Pagmamasid ng dila",
            "km": "ការសង្កេតអណ្តាត", "lo": "ການສັງເກດລີ້ນ", "my": "လျှာစောင့်ကြည့်ခြင်း"
        ],
        "common.refresh": [
            "zh-CN": "刷新", "en": "Refresh", "th": "รีเฟรช", "vi": "Làm mới", "id": "Segarkan",
            "ms": "Muat semula", "fil": "I-refresh", "km": "ធ្វើឱ្យស្រស់", "lo": "ໂຫຼດຄືນ", "my": "ပြန်လည်စတင်"
        ],
        "section.services": [
            "zh-CN": "康养服务", "en": "Care services", "th": "บริการดูแล", "vi": "Dịch vụ chăm sóc",
            "id": "Layanan perawatan", "ms": "Perkhidmatan penjagaan", "fil": "Serbisyo sa pangangalaga",
            "km": "សេវាថែទាំ", "lo": "ບໍລິການດູແລ", "my": "စောင့်ရှောက်ရေးဝန်ဆောင်မှု"
        ],
        "profile.greeting": [
            "zh-CN": "每日问候语", "en": "Daily greeting", "th": "คำทักทายประจำวัน", "vi": "Lời chào hằng ngày",
            "id": "Sapaan harian", "ms": "Salam harian", "fil": "Pang-araw-araw na pagbati",
            "km": "ការស្វាគមន៍ប្រចាំថ្ងៃ", "lo": "ຄຳທັກທາຍປະຈຳວັນ", "my": "နေ့စဉ်နှုတ်ဆက်စကား"
        ],
        "profile.referral": [
            "zh-CN": "推荐有礼", "en": "Refer a friend", "th": "แนะนำเพื่อน", "vi": "Giới thiệu bạn bè",
            "id": "Ajak teman", "ms": "Jemput rakan", "fil": "Mag-refer ng kaibigan",
            "km": "ណែនាំមិត្តភក្តិ", "lo": "ແນະນຳໝູ່ເພື່ອນ", "my": "မိတ်ဆွေမိတ်ဆက်"
        ],
        "profile.consent": [
            "zh-CN": "知情同意与安全", "en": "Consent and safety", "th": "ความยินยอมและความปลอดภัย",
            "vi": "Đồng thuận và an toàn", "id": "Persetujuan dan keamanan",
            "ms": "Persetujuan dan keselamatan", "fil": "Pahintulot at kaligtasan",
            "km": "ការយល់ព្រម និងសុវត្ថិភាព", "lo": "ການຍິນຍອມ ແລະ ຄວາມປອດໄພ", "my": "သဘောတူညီမှုနှင့် လုံခြုံရေး"
        ],
        "profile.language": [
            "zh-CN": "语言", "en": "Language", "th": "ภาษา", "vi": "Ngôn ngữ", "id": "Bahasa",
            "ms": "Bahasa", "fil": "Wika", "km": "ភាសា", "lo": "ພາສາ", "my": "ဘာသာစကား"
        ],
        "profile.elder": [
            "zh-CN": "长辈模式", "en": "Elder mode", "th": "โหมดผู้สูงอายุ", "vi": "Chế độ người lớn tuổi",
            "id": "Mode lansia", "ms": "Mod warga emas", "fil": "Elder mode",
            "km": "របៀបមនុស្សចាស់", "lo": "ໂໝດຜູ້ສູງອາຍຸ", "my": "သက်ကြီးမုဒ်"
        ],
        "profile.about": [
            "zh-CN": "关于", "en": "About", "th": "เกี่ยวกับ", "vi": "Giới thiệu", "id": "Tentang",
            "ms": "Perihal", "fil": "Tungkol", "km": "អំពី", "lo": "ກ່ຽວກັບ", "my": "အကြောင်း"
        ],
        "chat.q1": [
            "zh-CN": "今日我身体状态如何？", "en": "How is my body today?", "th": "วันนี้ร่างกายฉันเป็นอย่างไร?",
            "vi": "Hôm nay cơ thể tôi thế nào?", "id": "Bagaimana kondisi tubuh saya hari ini?",
            "ms": "Bagaimana keadaan badan saya hari ini?", "fil": "Kumusta ang katawan ko ngayon?",
            "km": "ថ្ងៃនេះរាងកាយខ្ញុំយ៉ាងណា?", "lo": "ມື້ນີ້ຮ່າງກາຍຂ້ອຍເປັນແນວໃດ?", "my": "ယနေ့ ကျွန်ုပ်ခန္ဓာကိုယ် ဘယ်လိုနေလဲ?"
        ],
        "chat.q2": [
            "zh-CN": "最近睡眠不好怎么办？", "en": "What can I do about poor sleep lately?",
            "th": "ช่วงนี้นอนไม่ดีควรทำอย่างไร?", "vi": "Dạo này ngủ kém thì làm sao?",
            "id": "Akhir-akhir ini susah tidur, apa yang harus saya lakukan?",
            "ms": "Kebelakangan ini sukar tidur, apa patut saya buat?",
            "fil": "Ano ang gagawin ko sa hindi magandang tulog?",
            "km": "ពេលថ្មីៗនេះគេងមិនលក់ ត្រូវធ្វើដូចម្តេច?",
            "lo": "ຜູ້ດຽວນີ້ນອນບໍ່ຫຼັບ ຄວນເຮັດແນວໃດ?",
            "my": "ဒီရက်ပိုင်း အိပ်မပျော်ရင် ဘယ်လိုလုပ်ရမလဲ?"
        ],
        "chat.q3": [
            "zh-CN": "我今天该怎么吃？", "en": "What should I eat today?",
            "th": "วันนี้ฉันควรกินอะไร?", "vi": "Hôm nay tôi nên ăn gì?",
            "id": "Hari ini saya sebaiknya makan apa?", "ms": "Hari ini saya patut makan apa?",
            "fil": "Ano ang dapat kong kainin ngayon?", "km": "ថ្ងៃនេះខ្ញុំគួរញ៉ាំអ្វី?",
            "lo": "ມື້ນີ້ຂ້ອຍຄວນກິນຫຍັງ?", "my": "ယနေ့ ဘာစားသင့်လဲ?"
        ],
        "chat.q4": [
            "zh-CN": "帮我看看复查安排", "en": "Help me check my follow-up plan",
            "th": "ช่วยดูตารางนัดตรวจของฉัน", "vi": "Giúp tôi xem lịch tái khám",
            "id": "Bantu lihat jadwal kontrol saya", "ms": "Bantu saya lihat jadual susulan",
            "fil": "Tulungan akong tingnan ang follow-up schedule ko",
            "km": "ជួយខ្ញុំមើលកាលវិភាគពិនិត្យឡើងវិញ", "lo": "ຊ່ວຍເບິ່ງຕາຕະລາງກວດຄືນ",
            "my": "ပြန်စစ်ဆေးရေးအစီအစဉ် ကြည့်ပေးပါ"
        ],
        "home.pill.report": [
            "zh-CN": "今日日报", "en": "Today's report", "th": "รายงานวันนี้", "vi": "Báo cáo hôm nay",
            "id": "Laporan hari ini", "ms": "Laporan hari ini", "fil": "Ulat ngayon",
            "km": "របាយការណ៍ថ្ងៃនេះ", "lo": "ລາຍງານມື້ນີ້", "my": "ယနေ့အစီရင်ခံစာ"
        ],
        "home.pill.goals": [
            "zh-CN": "目标与任务", "en": "Goals and tasks", "th": "เป้าหมายและงาน", "vi": "Mục tiêu và nhiệm vụ",
            "id": "Tujuan dan tugas", "ms": "Sasaran dan tugas", "fil": "Layunin at gawain",
            "km": "គោលដៅ និងភារកិច្ច", "lo": "ເປົ້າໝາຍ ແລະ ໜ້າວຽກ", "my": "ပန်းတိုင်နှင့် တာဝန်များ"
        ],
        "home.pill.devices": [
            "zh-CN": "设备", "en": "Devices", "th": "อุปกรณ์", "vi": "Thiết bị", "id": "Perangkat",
            "ms": "Peranti", "fil": "Mga device", "km": "ឧបករណ៍", "lo": "ອຸປະກອນ", "my": "စက်ပစ္စည်း"
        ],
        "metric.average": [
            "zh-CN": "平均", "en": "Average", "th": "เฉลี่ย", "vi": "Trung bình", "id": "Rata-rata",
            "ms": "Purata", "fil": "Average", "km": "មធ្យម", "lo": "ສະເລ່ຍ", "my": "ပျမ်းမျှ"
        ],
        "metric.max": [
            "zh-CN": "最高", "en": "Highest", "th": "สูงสุด", "vi": "Cao nhất", "id": "Tertinggi",
            "ms": "Tertinggi", "fil": "Pinakamataas", "km": "ខ្ពស់បំផុត", "lo": "ສູງສຸດ", "my": "အမြင့်ဆုံး"
        ],
        "metric.min": [
            "zh-CN": "最低", "en": "Lowest", "th": "ต่ำสุด", "vi": "Thấp nhất", "id": "Terendah",
            "ms": "Terendah", "fil": "Pinakamababa", "km": "ទាបបំផុត", "lo": "ຕ່ຳສຸດ", "my": "အနိမ့်ဆုံး"
        ],
        "records.exams": [
            "zh-CN": "体检记录", "en": "Checkups", "th": "บันทึกตรวจสุขภาพ", "vi": "Hồ sơ khám",
            "id": "Pemeriksaan", "ms": "Pemeriksaan", "fil": "Checkup", "km": "កំណត់ត្រាពិនិត្យ",
            "lo": "ບັນທຶກກວດ", "my": "ကျန်းမာရေးစစ်ဆေးမှု"
        ],
        "records.reports": [
            "zh-CN": "检查报告", "en": "Reports", "th": "รายงานตรวจ", "vi": "Báo cáo",
            "id": "Laporan", "ms": "Laporan", "fil": "Ulat", "km": "របាយការណ៍",
            "lo": "ລາຍງານ", "my": "အစီရင်ခံစာ"
        ],
        "records.documents": [
            "zh-CN": "健康文档", "en": "Documents", "th": "เอกสารสุขภาพ", "vi": "Tài liệu",
            "id": "Dokumen", "ms": "Dokumen", "fil": "Dokumento", "km": "ឯកសារ",
            "lo": "ເອກະສານ", "my": "စာရွက်စာတမ်း"
        ],
        "records.timeline": [
            "zh-CN": "时间线", "en": "Timeline", "th": "ไทม์ไลน์", "vi": "Dòng thời gian",
            "id": "Linimasa", "ms": "Garis masa", "fil": "Timeline", "km": "បន្ទាត់ពេលវេលា",
            "lo": "ເສັ້ນເວລາ", "my": "အချိန်ဇယား"
        ],
        "home.quick.voice": [
            "zh-CN": "语音问询", "en": "Voice chat", "th": "ถามด้วยเสียง", "vi": "Hỏi bằng giọng nói",
            "id": "Tanya suara", "ms": "Tanya suara", "fil": "Voice chat", "km": "សួរដោយសំឡេង",
            "lo": "ຖາມດ້ວຍສຽງ", "my": "အသံဖြင့်မေးမြန်း"
        ],
        "home.quick.archive": [
            "zh-CN": "健康档案", "en": "Health records", "th": "บันทึกสุขภาพ", "vi": "Hồ sơ sức khỏe",
            "id": "Rekam kesehatan", "ms": "Rekod kesihatan", "fil": "Rekord ng kalusugan",
            "km": "កំណត់ត្រាសុខភាព", "lo": "ບັນທຶກສຸຂະພາບ", "my": "ကျန်းမာရေးမှတ်တမ်း"
        ],
        "home.quick.alerts": [
            "zh-CN": "今日提醒", "en": "Today's reminders", "th": "การแจ้งเตือนวันนี้", "vi": "Nhắc nhở hôm nay",
            "id": "Pengingat hari ini", "ms": "Peringatan hari ini", "fil": "Mga paalala ngayon",
            "km": "ការរំលឹកថ្ងៃនេះ", "lo": "ການເຕືອນມື້ນີ້", "my": "ယနေ့သတိပေးချက်"
        ],
        "home.quick.family": [
            "zh-CN": "家庭", "en": "Family", "th": "ครอบครัว", "vi": "Gia đình", "id": "Keluarga",
            "ms": "Keluarga", "fil": "Pamilya", "km": "គ្រួសារ", "lo": "ຄອບຄົວ", "my": "မိသားစု"
        ],
        "membership.rights": [
            "zh-CN": "当前权益", "en": "Current benefits", "th": "สิทธิ์ปัจจุบัน", "vi": "Quyền lợi hiện tại",
            "id": "Manfaat saat ini", "ms": "Faedah semasa", "fil": "Kasalukuyang benepisyo",
            "km": "អត្ថប្រយោជន៍បច្ចុប្បន្ន", "lo": "ສິດທິປະໂຫຍດປັດຈຸບັນ", "my": "လက်ရှိအခွင့်အရေး"
        ],
        "membership.days_left": [
            "zh-CN": "剩余天数", "en": "Days left", "th": "วันที่เหลือ", "vi": "Số ngày còn lại",
            "id": "Sisa hari", "ms": "Baki hari", "fil": "Natitirang araw",
            "km": "ថ្ងៃនៅសល់", "lo": "ມື້ທີ່ເຫຼືອ", "my": "လက်ကျန်ရက်"
        ],
        "membership.expires_at": [
            "zh-CN": "有效期至", "en": "Valid until", "th": "ใช้ได้ถึง", "vi": "Có hiệu lực đến",
            "id": "Berlaku hingga", "ms": "Sah sehingga", "fil": "Valid hanggang",
            "km": "មានសុពលភាពដល់", "lo": "ໃຊ້ໄດ້ຮອດ", "my": "သက်တမ်းကုန်ဆုံးရက်"
        ],
        "membership.tier": [
            "zh-CN": "套餐档位", "en": "Plan tier", "th": "ระดับแพ็กเกจ", "vi": "Gói dịch vụ",
            "id": "Tingkat paket", "ms": "Tahap pakej", "fil": "Antas ng plano",
            "km": "កម្រិតកញ្ចប់", "lo": "ລະດັບແພັກເກດ", "my": "အစီအစဉ်အဆင့်"
        ],
        "archive.tab.archive": [
            "zh-CN": "档案", "en": "Profile", "th": "โปรไฟล์", "vi": "Hồ sơ", "id": "Profil",
            "ms": "Profil", "fil": "Profile", "km": "ប្រវត្តិរូប", "lo": "ໂປຣໄຟລ໌", "my": "ကိုယ်ရေးအချက်အလက်"
        ],
        "archive.tab.checkups": [
            "zh-CN": "体检", "en": "Checkups", "th": "ตรวจสุขภาพ", "vi": "Khám bệnh", "id": "Pemeriksaan",
            "ms": "Pemeriksaan", "fil": "Checkup", "km": "ពិនិត្យសុខភាព", "lo": "ກວດສຸຂະພາບ", "my": "ကျန်းမာရေးစစ်ဆေးမှု"
        ],
        "archive.tab.family": [
            "zh-CN": "家人", "en": "Family", "th": "ครอบครัว", "vi": "Gia đình", "id": "Keluarga",
            "ms": "Keluarga", "fil": "Pamilya", "km": "គ្រួសារ", "lo": "ຄອບຄົວ", "my": "မိသားစု"
        ],
        "archive.tab.devices": [
            "zh-CN": "设备", "en": "Devices", "th": "อุปกรณ์", "vi": "Thiết bị", "id": "Perangkat",
            "ms": "Peranti", "fil": "Device", "km": "ឧបករណ៍", "lo": "ອຸປະກອນ", "my": "စက်ပစ္စည်း"
        ],
        "device.sync_once": [
            "zh-CN": "同步一次", "en": "Sync now", "th": "ซิงค์เลย", "vi": "Đồng bộ ngay",
            "id": "Sinkronkan", "ms": "Segerakkan", "fil": "I-sync ngayon", "km": "ធ្វើសមកាលកម្ម",
            "lo": "ຊິງຄ໌ດຽວນີ້", "my": "ယခုပြန်လည်ချိန်ကိုက်"
        ],
        "device.unbind": [
            "zh-CN": "解绑设备", "en": "Unbind device", "th": "ยกเลิกการผูกอุปกรณ์", "vi": "Hủy liên kết",
            "id": "Lepas perangkat", "ms": "Nyahikat peranti", "fil": "I-unbind ang device",
            "km": "ផ្ដាច់ឧបករណ៍", "lo": "ຍົກເລີກການເຊື່ອມຕໍ່", "my": "စက်ပစ္စည်းချိတ်ဆက်မှုဖျက်ရန်"
        ],
        "tongue.capture": [
            "zh-CN": "拍照 / 选择舌象照片", "en": "Take / choose tongue photo", "th": "ถ่าย/เลือกรูปลิ้น",
            "vi": "Chụp/chọn ảnh lưỡi", "id": "Ambil/pilih foto lidah", "ms": "Ambil/pilih foto lidah",
            "fil": "Kunan/pumili ng larawan ng dila", "km": "ថត/ជ្រើសរូបអណ្តាត",
            "lo": "ຖ່າຍ/ເລືອກຮູບລີ້ນ", "my": "လျှာပုံရိုက်/ရွေးပါ"
        ],
        "coach.consult": [
            "zh-CN": "发起咨询", "en": "Start consultation", "th": "เริ่มปรึกษา", "vi": "Bắt đầu tư vấn",
            "id": "Mulai konsultasi", "ms": "Mula perundingan", "fil": "Simulan ang konsultasyon",
            "km": "ចាប់ផ្តើមប្រឹក្សា", "lo": "ເລີ່ມປຶກສາ", "my": "ဆွေးနွေးတိုင်ပင်မည်"
        ],
        "auth.nickname": [
            "zh-CN": "昵称", "en": "Nickname", "th": "ชื่อเล่น", "vi": "Biệt danh", "id": "Nama panggilan",
            "ms": "Nama panggilan", "fil": "Palayaw", "km": "ឈ្មោះហៅ", "lo": "ຊື່ຫຼິ້ນ", "my": "အမည်ပြောင်"
        ],
        "auth.phone": [
            "zh-CN": "手机号", "en": "Phone number", "th": "เบอร์โทรศัพท์", "vi": "Số điện thoại",
            "id": "Nomor telepon", "ms": "Nombor telefon", "fil": "Numero ng telepono",
            "km": "លេខទូរស័ព្ទ", "lo": "ເບີໂທ", "my": "ဖုန်းနံပါတ်"
        ],
        "auth.password": [
            "zh-CN": "密码", "en": "Password", "th": "รหัสผ่าน", "vi": "Mật khẩu", "id": "Kata sandi",
            "ms": "Kata laluan", "fil": "Password", "km": "ពាក្យសម្ងាត់", "lo": "ລະຫັດຜ່ານ", "my": "စကားဝှက်"
        ],
        "auth.register": [
            "zh-CN": "注册并登录", "en": "Sign up and log in", "th": "สมัครและเข้าสู่ระบบ", "vi": "Đăng ký và đăng nhập",
            "id": "Daftar dan masuk", "ms": "Daftar dan log masuk", "fil": "Mag-sign up at mag-log in",
            "km": "ចុះឈ្មោះ និងចូល", "lo": "ລົງທະບຽນ ແລະ ເຂົ້າໃຊ້", "my": "စာရင်းသွင်းပြီး ဝင်ရောက်ရန်"
        ],
        "tongue.tongue_color": [
            "zh-CN": "舌色", "en": "Tongue color", "th": "สีลิ้น", "vi": "Màu lưỡi", "id": "Warna lidah",
            "ms": "Warna lidah", "fil": "Kulay ng dila", "km": "ពណ៌អណ្តាត", "lo": "ສີລີ້ນ", "my": "လျှာအရောင်"
        ],
        "tongue.tongue_shape": [
            "zh-CN": "舌形", "en": "Tongue shape", "th": "รูปลิ้น", "vi": "Hình dạng lưỡi", "id": "Bentuk lidah",
            "ms": "Bentuk lidah", "fil": "Hugis ng dila", "km": "រូបរាងអណ្តាត", "lo": "ຮູບຊົງລີ້ນ", "my": "လျှာပုံသဏ္ဌာန်"
        ],
        "tongue.coating_color": [
            "zh-CN": "苔色", "en": "Coating color", "th": "สีฝ้าลิ้น", "vi": "Màu rêu lưỡi", "id": "Warna selaput",
            "ms": "Warna selaput", "fil": "Kulay ng sapin", "km": "ពណ៌ស្រទាប់", "lo": "ສີຝ້າລີ້ນ", "my": "လျှာအလွှာအရောင်"
        ],
        "tongue.coating_texture": [
            "zh-CN": "苔质", "en": "Coating texture", "th": "ลักษณะฝ้าลิ้น", "vi": "Tính chất rêu lưỡi",
            "id": "Tekstur selaput", "ms": "Tekstur selaput", "fil": "Tekstura ng sapin",
            "km": "លក្ខណៈស្រទាប់", "lo": "ລັກສະນະຝ້າ", "my": "လျှာအလွှာအသွင်အပြင်"
        ],
        "records.completeness": [
            "zh-CN": "档案完整度", "en": "Profile completeness", "th": "ความครบถ้วนของโปรไฟล์",
            "vi": "Độ đầy đủ hồ sơ", "id": "Kelengkapan profil", "ms": "Kelengkapan profil",
            "fil": "Pagkakumpleto ng profile", "km": "ភាពពេញលេញនៃប្រវត្តិរូប",
            "lo": "ຄວາມຄົບຖ້ວນຂອງໂປຣໄຟລ໌", "my": "ကိုယ်ရေးအချက်အလက် ပြည့်စုံမှု"
        ],
        "family.invite": [
            "zh-CN": "邀请家人", "en": "Invite family", "th": "เชิญครอบครัว", "vi": "Mời gia đình",
            "id": "Undang keluarga", "ms": "Jemput keluarga", "fil": "Anyayahan ang pamilya",
            "km": "អញ្ជើញគ្រួសារ", "lo": "ເຊີນຄອບຄົວ", "my": "မိသားစုဖိတ်ခေါ်"
        ],
        "family.members": [
            "zh-CN": "家庭成员", "en": "Family members", "th": "สมาชิกครอบครัว", "vi": "Thành viên gia đình",
            "id": "Anggota keluarga", "ms": "Ahli keluarga", "fil": "Mga miyembro ng pamilya",
            "km": "សមាជិកគ្រួសារ", "lo": "ສະມາຊິກຄອບຄົວ", "my": "မိသားစုဝင်များ"
        ],
        "family.pending": [
            "zh-CN": "待审批加入申请", "en": "Pending join requests", "th": "คำขอเข้าร่วมที่รออนุมัติ",
            "vi": "Yêu cầu chờ duyệt", "id": "Permintaan menunggu", "ms": "Permohonan menunggu",
            "fil": "Mga hinihintay na kahilingan", "km": "សំណើរង់ចាំអនុម័ត",
            "lo": "ຄຳຮ້ອງລໍຖ້າອະນຸມັດ", "my": "အတည်ပြုရန် တောင်းဆိုမှုများ"
        ],
        "privacy.export": [
            "zh-CN": "导出我的数据", "en": "Export my data", "th": "ส่งออกข้อมูลของฉัน", "vi": "Xuất dữ liệu của tôi",
            "id": "Ekspor data saya", "ms": "Eksport data saya", "fil": "I-export ang data ko",
            "km": "នាំចេញទិន្នន័យរបស់ខ្ញុំ", "lo": "ສົ່ງອອກຂໍ້ມູນຂອງຂ້ອຍ", "my": "ကျွန်ုပ်၏ဒေတာ ထုတ်ယူရန်"
        ],
        "privacy.delete": [
            "zh-CN": "删除数据", "en": "Delete data", "th": "ลบข้อมูล", "vi": "Xóa dữ liệu",
            "id": "Hapus data", "ms": "Padam data", "fil": "Burahin ang data",
            "km": "លុបទិន្នន័យ", "lo": "ລຶບຂໍ້ມູນ", "my": "ဒေတာဖျက်ရန်"
        ],
        "membership.plans": [
            "zh-CN": "会员套餐", "en": "Membership plans", "th": "แพ็กเกจสมาชิก", "vi": "Gói hội viên",
            "id": "Paket keanggotaan", "ms": "Pakej keahlian", "fil": "Mga plano ng miyembro",
            "km": "កញ្ចប់សមាជិក", "lo": "ແພັກເກດສະມາຊິກ", "my": "အဖွဲ့ဝင်အစီအစဉ်"
        ],
        "membership.refresh": [
            "zh-CN": "刷新权益", "en": "Refresh benefits", "th": "รีเฟรชสิทธิ์", "vi": "Làm mới quyền lợi",
            "id": "Segarkan manfaat", "ms": "Muat semula faedah", "fil": "I-refresh ang benepisyo",
            "km": "ធ្វើឱ្យស្រស់អត្ថប្រយោជន៍", "lo": "ໂຫຼດສິດທິຄືນ", "my": "အခွင့်အရေး ပြန်လည်စတင်"
        ],
        "report.summary": [
            "zh-CN": "今日总结", "en": "Today's summary", "th": "สรุปวันนี้", "vi": "Tóm tắt hôm nay",
            "id": "Ringkasan hari ini", "ms": "Ringkasan hari ini", "fil": "Buod ngayon",
            "km": "សេចក្តីសង្ខេបថ្ងៃនេះ", "lo": "ສະຫຼຸບມື້ນີ້", "my": "ယနေ့အနှစ်ချုပ်"
        ],
        "login.enter": [
            "zh-CN": "进入我的康养空间", "en": "Enter my care space", "th": "เข้าสู่พื้นที่ดูแลของฉัน",
            "vi": "Vào không gian chăm sóc của tôi", "id": "Masuk ruang perawatan saya",
            "ms": "Masuk ruang penjagaan saya", "fil": "Pumasok sa care space ko",
            "km": "ចូលកាន់កន្លែងថែទាំរបស់ខ្ញុំ", "lo": "ເຂົ້າຫ້ອງດູແລຂອງຂ້ອຍ",
            "my": "ကျွန်ုပ်၏စောင့်ရှောက်ရေးနေရာသို့ ဝင်ရန်"
        ],
        "profile.membership": [
            "zh-CN": "会员中心", "en": "Membership", "th": "ศูนย์สมาชิก", "vi": "Trung tâm hội viên",
            "id": "Pusat keanggotaan", "ms": "Pusat keahlian", "fil": "Sentro ng miyembro",
            "km": "មជ្ឈមណ្ឌលសមាជិក", "lo": "ສູນສະມາຊິກ", "my": "အဖွဲ့ဝင်စင်တာ"
        ],
        "profile.family": [
            "zh-CN": "家庭", "en": "Family", "th": "ครอบครัว", "vi": "Gia đình", "id": "Keluarga",
            "ms": "Keluarga", "fil": "Pamilya", "km": "គ្រួសារ", "lo": "ຄອບຄົວ", "my": "မိသားစု"
        ],
        "profile.devices": [
            "zh-CN": "设备与数据", "en": "Devices & data", "th": "อุปกรณ์และข้อมูล", "vi": "Thiết bị & dữ liệu",
            "id": "Perangkat & data", "ms": "Peranti & data", "fil": "Device at data",
            "km": "ឧបករណ៍ និងទិន្នន័យ", "lo": "ອຸປະກອນ ແລະ ຂໍ້ມູນ", "my": "စက်ပစ္စည်းနှင့်ဒေတာ"
        ],
        "profile.privacy": [
            "zh-CN": "隐私与数据", "en": "Privacy & data", "th": "ความเป็นส่วนตัวและข้อมูล", "vi": "Quyền riêng tư & dữ liệu",
            "id": "Privasi & data", "ms": "Privasi & data", "fil": "Privacy at data",
            "km": "ភាពឯកជន និងទិន្នន័យ", "lo": "ຄວາມເປັນສ່ວນຕົວ ແລະ ຂໍ້ມູນ", "my": "ကိုယ်ရေးလုံခြုံမှုနှင့်ဒေတာ"
        ],
        "profile.monitor": [
            "zh-CN": "后台监测", "en": "Background monitoring", "th": "การตรวจสอบเบื้องหลัง",
            "vi": "Giám sát nền", "id": "Pemantauan latar", "ms": "Pemantauan latar",
            "fil": "Pagsubaybay sa background", "km": "ការត្រួតពិនិត្យផ្ទៃខាងក្រោយ",
            "lo": "ການຕິດຕາມພື້ນຫຼັງ", "my": "နောက်ခံစောင့်ကြည့်မှု"
        ],
        "profile.install": [
            "zh-CN": "安装与更新", "en": "Install & update", "th": "ติดตั้งและอัปเดต", "vi": "Cài đặt & cập nhật",
            "id": "Pasang & perbarui", "ms": "Pasang & kemas kini", "fil": "I-install at i-update",
            "km": "ដំឡើង និងធ្វើបច្ចុប្បន្នភាព", "lo": "ຕິດຕັ້ງ ແລະ ອັບເດດ", "my": "တပ်ဆင်ခြင်းနှင့် အပ်ဒိတ်"
        ],
        "login.register": [            "zh-CN": "还没有账号？去注册", "en": "No account? Sign up", "th": "ไม่มีบัญชี? สมัคร",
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
