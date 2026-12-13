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
        // 2026-12-12: 数据超过 5 分钟硬规则时标注"过期"，与 Android/Harmony 同口径。
        "home.stale": [
            "zh-CN": "数据过期 ", "en": "Stale ", "th": "ข้อมูลเก่า ", "vi": "Quá cũ ",
            "id": "Kedaluwarsa ", "ms": "Lapuk ", "fil": "Luma na ", "km": "ចាស់ ",
            "lo": "ເກົ່າ ", "my": "ဟောင်းနေသည် "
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
        "profile.search": [
            "zh-CN": "搜索功能", "en": "Search", "th": "ค้นหา", "vi": "Tìm kiếm",
            "id": "Cari", "ms": "Cari", "fil": "Maghanap", "km": "ស្វែងរក",
            "lo": "ຄົ້ນຫາ", "my": "ရှာဖွေ"
        ],
        "profile.search.hint": [
            "zh-CN": "功能 / 报告 / 设备 / 设置", "en": "Features / reports / devices / settings",
            "th": "ฟังก์ชัน / รายงาน / อุปกรณ์ / การตั้งค่า", "vi": "Tính năng / báo cáo / thiết bị / cài đặt",
            "id": "Fitur / laporan / perangkat / pengaturan", "ms": "Ciri / laporan / peranti / tetapan",
            "fil": "Feature / reports / device / settings", "km": "មុខងារ / របាយការណ៍ / ឧបករណ៍ / ការកំណត់",
            "lo": "ຟັງຊັນ / ລາຍງານ / ອຸປະກອນ / ການຕັ້ງຄ່າ", "my": "လုပ်ဆောင်ချက် / အစီရင်ခံစာ / စက် / ဆက်တင်"
        ],
        "profile.search.recent": [
            "zh-CN": "最近使用", "en": "Recently used", "th": "ใช้ล่าสุด", "vi": "Dùng gần đây",
            "id": "Terakhir digunakan", "ms": "Baru digunakan", "fil": "Huling ginamit",
            "km": "ប្រើថ្មីៗ", "lo": "ໃຊ້ລ່າສຸດ", "my": "မကြာသေးမီ အသုံးပြု"
        ],
        "profile.search.empty": [
            "zh-CN": "没有找到，换个关键词试试", "en": "No matches. Try another keyword.",
            "th": "ไม่พบรายการ ลองคำอื่น", "vi": "Không tìm thấy. Thử từ khóa khác.",
            "id": "Tidak ditemukan. Coba kata kunci lain.", "ms": "Tiada padanan. Cuba kata kunci lain.",
            "fil": "Walang nahanap. Subukan ang ibang keyword.", "km": "រកមិនឃើញ។ សូមព្យាយាមពាក្យផ្សេង។",
            "lo": "ບໍ່ພົບ. ລອງຄຳອື່ນ.", "my": "မတွေ့ပါ။ အခြားစကားလုံး စမ်းပါ။"
        ],
        "profile.group.account": [
            "zh-CN": "账号与权益", "en": "Account & Benefits", "th": "บัญชีและสิทธิประโยชน์",
            "vi": "Tài khoản & Quyền lợi", "id": "Akun & Manfaat", "ms": "Akaun & Faedah",
            "fil": "Account at Benepisyo", "km": "គណនី និងអត្ថប្រយោជន៍",
            "lo": "ບັນຊີ ແລະ ສິດທິປະໂຫຍດ", "my": "အကောင့်နှင့် အကျိုးခံစားခွင့်"
        ],
        "profile.group.health": [
            "zh-CN": "健康档案与计划", "en": "Health Records & Plans", "th": "บันทึกสุขภาพและแผน",
            "vi": "Hồ sơ sức khỏe & Kế hoạch", "id": "Rekam Kesehatan & Rencana",
            "ms": "Rekod Kesihatan & Pelan", "fil": "Health Records at Mga Plano",
            "km": "កំណត់ត្រាសុខភាព និងផែនការ", "lo": "ບັນທຶກສຸຂະພາບ ແລະ ແຜນ",
            "my": "ကျန်းမာရေးမှတ်တမ်းနှင့် အစီအစဉ်"
        ],
        "profile.group.voice": [
            "zh-CN": "语音与设备", "en": "Voice & Devices", "th": "เสียงและอุปกรณ์",
            "vi": "Giọng nói & Thiết bị", "id": "Suara & Perangkat", "ms": "Suara & Peranti",
            "fil": "Boses at Device", "km": "សំឡេង និងឧបករណ៍", "lo": "ສຽງ ແລະ ອຸປະກອນ",
            "my": "အသံနှင့် စက်များ"
        ],
        "profile.group.family": [
            "zh-CN": "家人与安全", "en": "Family & Safety", "th": "ครอบครัวและความปลอดภัย",
            "vi": "Gia đình & An toàn", "id": "Keluarga & Keamanan", "ms": "Keluarga & Keselamatan",
            "fil": "Pamilya at Kaligtasan", "km": "គ្រួសារ និងសុវត្ថិភាព",
            "lo": "ຄອບຄົວ ແລະ ຄວາມປອດໄພ", "my": "မိသားစုနှင့် လုံခြုံရေး"
        ],
        "profile.group.settings": [
            "zh-CN": "设置与帮助", "en": "Settings & Help", "th": "การตั้งค่าและช่วยเหลือ",
            "vi": "Cài đặt & Trợ giúp", "id": "Pengaturan & Bantuan", "ms": "Tetapan & Bantuan",
            "fil": "Settings at Tulong", "km": "ការកំណត់ និងជំនួយ", "lo": "ການຕັ້ງຄ່າ ແລະ ຊ່ວຍເຫຼືອ",
            "my": "ဆက်တင်နှင့် အကူအညီ"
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
        "metric.insight.title": [
            "zh-CN": "解读与建议", "en": "Insights & advice", "th": "ข้อมูลเชิงลึกและคำแนะนำ",
            "vi": "Nhận định & gợi ý", "id": "Wawasan & saran", "ms": "Pandangan & cadangan",
            "fil": "Insight at payo", "km": "ការយល់ដឹង និងដំបូន្មាន",
            "lo": "ຂໍ້ມູນເຊີງເລິກ ແລະ ຄຳແນະນຳ", "my": "ထိုးထွင်းသိမြင်မှုနှင့် အကြံပြုချက်"
        ],
        "metric.profile.title": [
            "zh-CN": "结合你的健康档案", "en": "Based on your health profile",
            "th": "ตามโปรไฟล์สุขภาพของคุณ", "vi": "Dựa trên hồ sơ sức khỏe của bạn",
            "id": "Berdasarkan profil kesehatan Anda", "ms": "Berdasarkan profil kesihatan anda",
            "fil": "Batay sa iyong health profile", "km": "ផ្អែកលើប្រវត្តិសុខភាពរបស់អ្នក",
            "lo": "ອີງໃສ່ໂປຣໄຟລ໌ສຸຂະພາບຂອງທ່ານ", "my": "သင့်ကျန်းမာရေးမှတ်တမ်းအပေါ် အခြေခံ"
        ],
        "sleep.night": [
            "zh-CN": "昨晚整夜", "en": "Last night", "th": "ทั้งคืนเมื่อคืน", "vi": "Cả đêm qua",
            "id": "Semalam penuh", "ms": "Malam tadi", "fil": "Buong gabi kagabi",
            "km": "ពេញមួយយប់ម្សិលមិញ", "lo": "ເຕັມຄືນມື້ວານ", "my": "မနေ့ည တစ်ညလုံး"
        ],
        "sleep.nap": [
            "zh-CN": "今日午睡", "en": "Today's nap", "th": "งีบวันนี้", "vi": "Giấc trưa hôm nay",
            "id": "Tidur siang hari ini", "ms": "Tidur siang hari ini", "fil": "Umaga ngayon",
            "km": "ដេកថ្ងៃនេះ", "lo": "ນອນກາງເວັນມື້ນີ້", "my": "ဒီနေ့ နေ့လယ်အိပ်"
        ],
        "sleep.none": [
            "zh-CN": "昨夜整夜还没有完整记录", "en": "No complete last-night sleep record yet",
            "th": "ยังไม่มีบันทึกการนอนทั้งคืนเมื่อคืน", "vi": "Chưa có bản ghi giấc ngủ cả đêm qua",
            "id": "Belum ada catatan tidur semalam yang lengkap",
            "ms": "Tiada rekod tidur malam tadi yang lengkap",
            "fil": "Wala pang kumpletong record ng buong gabing tulog",
            "km": "មិនទាន់មានកំណត់ត្រាដេកពេញមួយយប់ម្សិលមិញ",
            "lo": "ຍັງບໍ່ມີບັນທຶກການນອນເຕັມຄືນມື້ວານ",
            "my": "မနေ့ည တစ်ညလုံး အိပ်စက်မှု မှတ်တမ်း မပြည့်စုံသေးပါ"
        ],
        "history.delete": [
            "zh-CN": "删除对话", "en": "Delete conversation", "th": "ลบบทสนทนา",
            "vi": "Xóa cuộc trò chuyện", "id": "Hapus percakapan", "ms": "Padam perbualan",
            "fil": "Delete conversation", "km": "លុបការសន្ទនា", "lo": "ລຶບການສົນທະນາ",
            "my": "စကားပြောခန်း ဖျက်ရန်"
        ],
        "history.delete.note": [
            "zh-CN": "删除后不可恢复。", "en": "This cannot be undone.", "th": "ลบแล้วไม่สามารถกู้คืนได้",
            "vi": "Không thể hoàn tác sau khi xóa.", "id": "Tidak dapat dibatalkan setelah dihapus.",
            "ms": "Tidak boleh dibatalkan selepas dipadam.", "fil": "Hindi na maibabalik pagkatapos tanggalin.",
            "km": "មិនអាចសង្គ្រោះវិញបានទេបន្ទាប់ពីលុប។", "lo": "ລຶບແລ້ວບໍ່ສາມາດກູ້ຄືນໄດ້.",
            "my": "ဖျက်ပြီးနောက် ပြန်လည်မရယူနိုင်ပါ။"
        ],
        "common.delete": [
            "zh-CN": "删除", "en": "Delete", "th": "ลบ", "vi": "Xóa", "id": "Hapus",
            "ms": "Padam", "fil": "Delete", "km": "លុប", "lo": "ລຶບ", "my": "ဖျက်ရန်"
        ],
        "common.cancel": [
            "zh-CN": "取消", "en": "Cancel", "th": "ยกเลิก", "vi": "Hủy", "id": "Batal",
            "ms": "Batal", "fil": "Cancel", "km": "បោះបង់", "lo": "ຍົກເລີກ", "my": "ပယ်ဖျက်"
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
        ],
        "care.title": [
            "zh-CN": "康养关怀", "en": "Wellness Care", "th": "การดูแลสุขภาพ", "vi": "Chăm sóc sức khỏe", "id": "Perawatan Kesehatan", "ms": "Penjagaan Kesihatan", "fil": "Pangangalaga sa Kalusugan", "km": "ការថែទាំសុខភាព", "lo": "ການດູແລສຸຂະພາບ", "my": "ကျန်းမာရေးစောင့်ရှောက်မှု"
        ],
        "care.week": [
            "zh-CN": "本周小结", "en": "Weekly Summary", "th": "สรุปประจำสัปดาห์", "vi": "Tóm tắt tuần này", "id": "Ringkasan Minggu Ini", "ms": "Ringkasan Mingguan", "fil": "Buod ng Linggo", "km": "សង្ខេបប្រចាំសប្តាហ៍", "lo": "ສະຫຼຸບປະຈຳອາທິດ", "my": "ဤအပတ်အကျဉ်းချုပ်"
        ],
        "care.checkin": [
            "zh-CN": "报个平安", "en": "Check In", "th": "แจ้งความปลอดภัย", "vi": "Báo bình an", "id": "Kabari Aman", "ms": "Lapor Selamat", "fil": "Magpaalam ng Ligtas", "km": "រាយការណ៍សុវត្ថិភាព", "lo": "ລາຍງານຄວາມປອດໄພ", "my": "လုံခြုံကြောင်းအကြောင်းကြား"
        ],
        "care.checkin.hint": [
            "zh-CN": "点一下，家人就会收到消息，不用打电话。", "en": "Tap once and your family will get the message—no need to call.", "th": "แตะครั้งเดียว ครอบครัวจะได้รับข้อความ ไม่ต้องโทรหา", "vi": "Chạm một cái, gia đình sẽ nhận được tin, không cần gọi điện.", "id": "Sentuh sekali, keluarga akan terima pesan, tidak perlu telepon.", "ms": "Sentuh sekali, keluarga akan terima mesej, tak perlu telefon.", "fil": "Pindot lang, makakatanggap ang pamilya ng mensahe, hindi na kailangang tumawag.", "km": "ប៉ះម្តង ក្រុមគ្រួសារនឹងទទួលសារ មិនចាំបាច់ទូរស័ព្ទទេ។", "lo": "ແຕະເທື່ອດຽວ ຄອບຄົວຈະໄດ້ຮັບຂໍ້ຄວາມ ບໍ່ຕ້ອງໂທຫາ.", "my": "တစ်ချက်နှိပ်ရုံဖြင့် မိသားစုက မက်ဆေ့ရမည်၊ ဖုန်းခေါ်စရာမလို။"
        ],
        "care.wake": [
            "zh-CN": "我起床了", "en": "I'm up", "th": "ฉันตื่นแล้ว", "vi": "Tôi dậy rồi", "id": "Saya sudah bangun", "ms": "Saya sudah bangun", "fil": "Gising na ako", "km": "ខ្ញុំក្រោកហើយ", "lo": "ຂ້ອຍຕື່ນແລ້ວ", "my": "ကျွန်တော် နိုးပြီ"
        ],
        "care.leave": [
            "zh-CN": "我出门了", "en": "I'm out", "th": "ฉันออกไปแล้ว", "vi": "Tôi ra ngoài rồi", "id": "Saya sudah keluar", "ms": "Saya sudah keluar", "fil": "Lumabas na ako", "km": "ខ្ញុំចេញទៅហើយ", "lo": "ຂ້ອຍອອກໄປແລ້ວ", "my": "ကျွန်တော် ထွက်သွားပြီ"
        ],
        "care.return": [
            "zh-CN": "我回来了", "en": "I'm back", "th": "ฉันกลับมาแล้ว", "vi": "Tôi về rồi", "id": "Saya sudah pulang", "ms": "Saya sudah balik", "fil": "Bumalik na ako", "km": "ខ្ញុំត្រឡប់មកវិញហើយ", "lo": "ຂ້ອຍກັບມາແລ້ວ", "my": "ကျွန်တော် ပြန်လာပြီ"
        ],
        "care.safe": [
            "zh-CN": "报个平安", "en": "Check In", "th": "แจ้งความปลอดภัย", "vi": "Báo bình an", "id": "Kabari Aman", "ms": "Lapor Selamat", "fil": "Magpaalam ng Ligtas", "km": "រាយការណ៍សុវត្ថិភាព", "lo": "ລາຍງານຄວາມປອດໄພ", "my": "လုံခြုံကြောင်းအကြောင်းကြား"
        ],
        "care.messages": [
            "zh-CN": "家人留言", "en": "Family message", "th": "ข้อความจากครอบครัว", "vi": "Lời nhắn gia đình", "id": "Pesan keluarga", "ms": "Mesej keluarga", "fil": "Mensahe ng pamilya", "km": "សារគ្រួសារ", "lo": "ຂໍ້ຄວາມຄອບຄົວ", "my": "မိသားစု မက်ဆေ့ခ်ျ"
        ],
        "care.no.messages": [
            "zh-CN": "还没有留言，先给家人说一句吧。", "en": "No messages yet, say something to your family first.", "th": "ยังไม่มีข้อความ พูดกับครอบครัวก่อนนะ", "vi": "Chưa có lời nhắn, hãy nói với gia đình trước nhé.", "id": "Belum ada pesan, sampaikan sesuatu ke keluarga dulu ya.", "ms": "Belum ada mesej, ucapkan sesuatu kepada keluarga dahulu.", "fil": "Wala pang mensahe, magsabi muna sa pamilya.", "km": "មិនទាន់មានសារទេ និយាយទៅក្រុមគ្រួសារមុនសិន។", "lo": "ຍັງບໍ່ມີຂໍ້ຄວາມ, ເວົ້າກັບຄອບຄົວກ່ອນເດີ້.", "my": "မှတ်ချက်မရှိသေးပါ၊ မိသားစုကို ဦးစွာပြောလိုက်ပါ။"
        ],
        "care.festivals": [
            "zh-CN": "节日与生日", "en": "Holidays and Birthdays", "th": "เทศกาลและวันเกิด", "vi": "Lễ hội và sinh nhật", "id": "Hari raya dan ulang tahun", "ms": "Perayaan dan hari lahir", "fil": "Pista at kaarawan", "km": "ពិធីបុណ្យ និងថ្ងៃកំណើត", "lo": "ງານບຸນ ແລະວັນເກີດ", "my": "ပွဲတော်များနှင့် မွေးနေ့များ"
        ],
        "care.none.upcoming": [
            "zh-CN": "45 天内没有节日或生日。", "en": "No holidays or birthdays within 45 days.", "th": "ไม่มีเทศกาลหรือวันเกิดใน 45 วัน", "vi": "Không có lễ hội hoặc sinh nhật trong 45 ngày.", "id": "Tidak ada hari raya atau ulang tahun dalam 45 hari.", "ms": "Tiada perayaan atau hari lahir dalam 45 hari.", "fil": "Walang pista o kaarawan sa loob ng 45 araw.", "km": "គ្មានពិធីបុណ្យ ឬថ្ងៃកំណើតក្នុងរយៈពេល ៤៥ ថ្ងៃ។", "lo": "ບໍ່ມີງານບຸນ ຫຼືວັນເກີດໃນ 45 ວັນ.", "my": "၄၅ ရက်အတွင်း ပွဲတော် သို့မဟုတ် မွေးနေ့မရှိပါ။"
        ],
        "care.sos": [
            "zh-CN": "紧急求助", "en": "Emergency Help", "th": "ขอความช่วยเหลือฉุกเฉิน", "vi": "Cứu khẩn cấp", "id": "Bantuan darurat", "ms": "Bantuan kecemasan", "fil": "Emergency na tulong", "km": "សុំជំនួយបន្ទាន់", "lo": "ຂໍຄວາມຊ່ວຍເຫຼືອສຸກເສີນ", "my": "အရေးပေါ်အကူအညီ"
        ],
        "care.sos.hint": [
            "zh-CN": "通知家人并共享当前位置；不会自动拨打 120。", "en": "Notify family and share your location; it will not automatically call 120.", "th": "แจ้งครอบครัวและแชร์ตำแหน่งปัจจุบัน; จะไม่โทร 120 อัตโนมัติ", "vi": "Thông báo cho gia đình và chia sẻ vị trí hiện tại; sẽ không tự động gọi 120.", "id": "Beri tahu keluarga dan bagikan lokasi saat ini; tidak akan menelepon 120 secara otomatis.", "ms": "Maklumkan keluarga dan kongsi lokasi semasa; tidak akan menghubungi 120 secara automatik.", "fil": "Ipaalam sa pamilya at ibahagi ang kasalukuyang lokasyon; hindi awtomatikong tatawag sa 120.", "km": "ជូនដំណឹងដល់គ្រួសារ និងចែករំលែកទីតាំងបច្ចុប្បន្ន; នឹងមិនហៅ 120 ដោយស្វ័យប្រវត្តិ។", "lo": "ແຈ້ງຄອບຄົວ ແລະ ແບ່ງປັນຕຳແໜ່ງປັດຈຸບັນ; ຈະບໍ່ໂທ 120 ອັດຕະໂນມັດ.", "my": "မိသားစုကို အကြောင်းကြားပြီး လက်ရှိတည်နေရာကို မျှဝေပါ; 120 ကို အလိုအလျောက် ခေါ်ဆိုမည်မဟုတ်ပါ။"
        ],
        "care.sos.confirm": [
            "zh-CN": "确认通知家人？家人会收到紧急提醒；不会自动拨打 120。", "en": "Confirm notifying family? They will receive an emergency alert; it will not automatically call 120.", "th": "ยืนยันการแจ้งครอบครัว? ครอบครัวจะได้รับการแจ้งเตือนฉุกเฉิน; จะไม่โทร 120 อัตโนมัติ", "vi": "Xác nhận thông báo cho gia đình? Gia đình sẽ nhận cảnh báo khẩn cấp; sẽ không tự động gọi 120.", "id": "Konfirmasi memberi tahu keluarga? Keluarga akan menerima peringatan darurat; tidak akan menelepon 120 secara otomatis.", "ms": "Sahkan maklumkan keluarga? Keluarga akan menerima amaran kecemasan; tidak akan menghubungi 120 secara automatik.", "fil": "Kumpirmahin ang pag-abiso sa pamilya? Makakatanggap sila ng emergency alert; hindi awtomatikong tatawag sa 120.", "km": "បញ្ជាក់ការជូនដំណឹងដល់គ្រួសារ? គ្រួសារនឹងទទួលការជូនដំណឹងបន្ទាន់; នឹងមិនហៅ 120 ដោយស្វ័យប្រវត្តិ។", "lo": "ຢືນຢັນການແຈ້ງຄອບຄົວ? ຄອບຄົວຈະໄດ້ຮັບການແຈ້ງເຕືອນສຸກເສີນ; ຈະບໍ່ໂທ 120 ອັດຕະໂນມັດ.", "my": "မိသားစုကို အကြောင်းကြားရန် အတည်ပြုမလား? မိသားစုသည် အရေးပေါ်သတိပေးချက် ရရှိမည်; 120 ကို အလိုအလျောက် ခေါ်ဆိုမည်မဟုတ်ပါ။"
        ],
        "care.sos.action": [
            "zh-CN": "通知家人", "en": "Notify family", "th": "แจ้งครอบครัว", "vi": "Thông báo cho gia đình", "id": "Beri tahu keluarga", "ms": "Maklumkan keluarga", "fil": "Ipaalam sa pamilya", "km": "ជូនដំណឹងដល់គ្រួសារ", "lo": "ແຈ້ງຄອບຄົວ", "my": "မိသားစုကို အကြောင်းကြားပါ"
        ],
        "care.dialect": [
            "zh-CN": "语音与方言", "en": "Voice and dialect", "th": "เสียงและภาษาถิ่น", "vi": "Giọng nói và phương ngữ", "id": "Suara dan dialek", "ms": "Suara dan dialek", "fil": "Boses at diyalekto", "km": "សំឡេង និងគ្រាមភាសា", "lo": "ສຽງ ແລະ ພາສາທ້ອງຖິ່ນ", "my": "အသံနှင့် ဒေသိယစကား"
        ],
        "care.dialect.hint": [
            "zh-CN": "选择后，回答会用对应口吻。", "en": "After selection, replies will match that tone.", "th": "เมื่อเลือกแล้ว คำตอบจะใช้สำนวนที่ตรงกัน", "vi": "Sau khi chọn, câu trả lời sẽ dùng giọng điệu tương ứng.", "id": "Setelah dipilih, jawaban akan menggunakan nada yang sesuai.", "ms": "Selepas dipilih, jawapan akan menggunakan nada yang sepadan.", "fil": "Pagkatapos pumili, ang sagot ay gagamit ng katumbas na tono.", "km": "បន្ទាប់ពីជ្រើសរើស ចម្លើយនឹងប្រើសំនៀងដែលត្រូវគ្នា។", "lo": "ຫຼັງຈາກເລືອກ ຄຳຕອບຈະໃຊ້ນ້ຳສຽງທີ່ກົງກັນ.", "my": "ရွေးချယ်ပြီးပါက အဖြေသည် သက်ဆိုင်သော လေသံဖြင့် ဖြေပါမည်။"
        ],
        "care.dialect.mandarin": [
            "zh-CN": "普通话", "en": "Mandarin", "th": "ภาษาจีนกลาง", "vi": "Tiếng Quan Thoại", "id": "Mandarin", "ms": "Mandarin", "fil": "Mandarin", "km": "ភាសាចិនកណ្តាល", "lo": "ພາສາຈີນກາງ", "my": "မန်ဒရင်း"
        ],
        "care.dialect.yue": [
            "zh-CN": "粤语", "en": "Cantonese", "th": "ภาษากวางตุ้ง", "vi": "Tiếng Quảng Đông", "id": "Kantonis", "ms": "Kantonis", "fil": "Cantonese", "km": "ភាសាកាតាំង", "lo": "ພາສາກວາງຕຸ້ງ", "my": "ကန်တုံ"
        ],
        "care.dialect.sichuan": [
            "zh-CN": "四川话", "en": "Sichuanese", "th": "ภาษเสฉวน", "vi": "Tiếng Tứ Xuyên", "id": "Sichuan", "ms": "Sichuan", "fil": "Sichuan", "km": "ភាសាស៊ីឈួន", "lo": "ພາສາຊີຈວນ", "my": "ဆီချွမ်"
        ],
        "care.privacy": [
            "zh-CN": "隐私与授权", "en": "Privacy & Authorization", "th": "ความเป็นส่วนตัวและการอนุญาต", "vi": "Quyền riêng tư và ủy quyền", "id": "Privasi & Otorisasi", "ms": "Privasi & Kebenaran", "fil": "Privacy at Pahintulot", "km": "ភាពឯកជន និងការអនុញ្ញាត", "lo": "ຄວາມເປັນສ່ວນຕົວ ແລະການອະນຸຍາດ", "my": "ကိုယ်ရေးကိုယ်တာနှင့် ခွင့်ပြုချက်"
        ],
        "care.privacy.hint": [
            "zh-CN": "麦克风、相册权限在系统设置里管理。", "en": "Manage microphone and photo permissions in system settings.", "th": "จัดการสิทธิ์ไมโครโฟนและอัลบั้มในตั้งค่าระบบ", "vi": "Quản lý quyền mic và thư viện ảnh trong cài đặt hệ thống.", "id": "Kelola izin mikrofon dan galeri di pengaturan sistem.", "ms": "Urus kebenaran mikrofon dan album dalam tetapan sistem.", "fil": "Pamahalaan ang mga pahintulot ng mikropono at album sa mga setting ng system.", "km": "គ្រប់គ្រងសិទ្ធិមីក្រូហ្វូន និងអាល់ប៊ុមនៅក្នុងការកំណត់ប្រព័ន្ធ។", "lo": "ຈັດການສິດອະນຸຍາດໄມໂຄຣໂຟນ ແລະອັລບັມໃນການຕັ້ງຄ່າລະບົບ.", "my": "မိုက်ခရိုဖုန်းနှင့် ဓာတ်ပုံအယ်လ်ဘမ်ခွင့်ပြုချက်များကို စနစ်ဆက်တင်များတွင် စီမံပါ။"
        ],
        "care.location": [
            "zh-CN": "外出定位", "en": "Outdoor Location", "th": "ตำแหน่งเมื่อออกนอกบ้าน", "vi": "Định vị khi ra ngoài", "id": "Lokasi Saat Keluar", "ms": "Lokasi Keluar", "fil": "Lokasyon Kapag Lumabas", "km": "ទីតាំងពេលចេញក្រៅ", "lo": "ຕຳແໜ່ງເມື່ອອອກນອກ", "my": "အပြင်ထွက်သည့်နေရာ"
        ],
        "care.on": [
            "zh-CN": "已开启", "en": "Enabled", "th": "เปิดแล้ว", "vi": "Đã bật", "id": "Aktif", "ms": "Diaktifkan", "fil": "Naka-on", "km": "បានបើក", "lo": "ເປີດແລ້ວ", "my": "ဖွင့်ထားသည်"
        ],
        "care.off": [
            "zh-CN": "已关闭", "en": "Closed", "th": "ปิดแล้ว", "vi": "Đã đóng", "id": "Ditutup", "ms": "Ditutup", "fil": "Sarado", "km": "បានបិទ", "lo": "ປິດແລ້ວ", "my": "ပိတ်ထားသည်"
        ],
        "care.withdraw": [
            "zh-CN": "撤回", "en": "Withdraw", "th": "ถอน", "vi": "Rút lại", "id": "Tarik kembali", "ms": "Tarik balik", "fil": "Bawiin", "km": "ដកវិញ", "lo": "ຖອນ", "my": "ပြန်ရုတ်သိမ်း"
        ],
        "care.regrant": [
            "zh-CN": "重新开启", "en": "Reopen", "th": "เปิดใหม่", "vi": "Mở lại", "id": "Buka kembali", "ms": "Buka semula", "fil": "Buksan muli", "km": "បើកឡើងវិញ", "lo": "ເປີດໃໝ່", "my": "ပြန်ဖွင့်သည်"
        ],
        "care.burnout": [
            "zh-CN": "照护者倦怠自评", "en": "Caregiver Burnout Self-Assessment", "th": "ประเมินความเหนื่อยล้าของผู้ดูแล", "vi": "Tự đánh giá kiệt sức người chăm sóc", "id": "Penilaian kelelahan pengasuh", "ms": "Penilaian keletihan penjaga", "fil": "Pagsusuri sa pagkapagod ng tagapag-alaga", "km": "ការវាយតម្លៃភាពអស់កម្លាំងអ្នកថែទាំ", "lo": "ການປະເມີນຄວາມເມື່ອຍລ້າຂອງຜູ້ເບິ່ງແຍງ", "my": "စောင့်ရှောက်သူ ပင်ပန်းမှု မိမိကိုယ်ကို အကဲဖြတ်ခြင်း"
        ],
        "care.burnout.hint": [
            "zh-CN": "6 道题，看看自己累到什么程度（不是诊断）。", "en": "6 questions to see how tired you are (not a diagnosis).", "th": "6 ข้อ ดูว่าตัวเองเหนื่อยแค่ไหน (ไม่ใช่การวินิจฉัย)", "vi": "6 câu hỏi để xem bạn mệt đến mức nào (không phải chẩn đoán).", "id": "6 pertanyaan untuk melihat seberapa lelah Anda (bukan diagnosis).", "ms": "6 soalan untuk lihat betapa penatnya anda (bukan diagnosis).", "fil": "6 tanong para malaman kung gaano ka pagod (hindi diagnosis).", "km": "៦ សំណួរ ដើម្បីមើលថាអ្នកហត់ប៉ុណ្ណា (មិនមែនជាការធ្វើរោគវិនិច្ឆ័យទេ)។", "lo": "6 ຄຳຖາມ ເພື່ອເບິ່ງວ່າເຈົ້າເມື່ອຍຫຼາຍປານໃດ (ບໍ່ແມ່ນການວິນິດໄສ).", "my": "မေးခွန်း ၆ ခု၊ သင်ဘယ်လောက်ပင်ပန်းနေလဲ ကြည့်ရန် (ရောဂါရှာဖွေမှုမဟုတ်ပါ)။"
        ],
        "care.submit": [
            "zh-CN": "提交", "en": "Submit", "th": "ส่ง", "vi": "Gửi", "id": "Kirim", "ms": "Hantar", "fil": "Isumite", "km": "ដាក់ស្នើ", "lo": "ສົ່ງ", "my": "တင်သွင်းရန်"
        ],
        "care.referral": [
            "zh-CN": "就医转介单", "en": "Medical referral form", "th": "ใบส่งต่อพบแพทย์", "vi": "Phiếu chuyển khám bệnh", "id": "Surat rujukan medis", "ms": "Borang rujukan perubatan", "fil": "Form ng referral sa doktor", "km": "លិខិតបញ្ជូនទៅពេទ្យ", "lo": "ໃບສົ່ງຕໍ່ໄປພົບໝໍ", "my": "ဆေးကုသမှုလွှဲပြောင်းလွှာ"
        ],
        "firstcheck.title": [
            "zh-CN": "今日首检", "en": "First check today", "th": "ตรวจแรกวันนี้", "vi": "Kiểm tra đầu tiên hôm nay", "id": "Pemeriksaan pertama hari ini", "ms": "Pemeriksaan pertama hari ini", "fil": "Unang check ngayon", "km": "ពិនិត្យដំបូងថ្ងៃនេះ", "lo": "ກວດຄັ້ງທຳອິດມື້ນີ້", "my": "ယနေ့ပထမဆုံးစစ်ဆေးမှု"
        ],
        "firstcheck.subtitle": [
            "zh-CN": "先拍正面照，再拍舌照；分析只作日常康养参考，不作诊断。", "en": "Take a front photo first, then a tongue photo; analysis is for daily wellness reference only, not diagnosis.", "th": "ถ่ายรูปด้านหน้าก่อน แล้วถ่ายรูปลิ้น; การวิเคราะห์ใช้เป็นข้อมูลอ้างอิงเพื่อสุขภาพประจำวันเท่านั้น ไม่ใช่การวินิจฉัย", "vi": "Chụp ảnh mặt trước trước, rồi chụp ảnh lưỡi; phân tích chỉ để tham khảo chăm sóc sức khỏe hàng ngày, không phải chẩn đoán.", "id": "Ambil foto depan dulu, lalu foto lidah; analisis hanya untuk referensi kesehatan harian, bukan diagnosis.", "ms": "Ambil gambar hadapan dahulu, kemudian gambar lidah; analisis hanya untuk rujukan kesihatan harian, bukan diagnosis.", "fil": "Kumuha muna ng front photo, pagkatapos ay tongue photo; ang pagsusuri ay para sa pang-araw-araw na wellness reference lamang, hindi diagnosis.", "km": "ថតរូបខាងមុខមុន រួចថតរូបអណ្តាត; ការវិភាគគ្រាន់តែជាឯកសារយោងសម្រាប់សុខភាពប្រចាំថ្ងៃ មិនមែនជាការធ្វើរោគវិនិច្ឆ័យទេ។", "lo": "ຖ່າຍຮູບດ້ານໜ້າກ່ອນ ແລ້ວຖ່າຍຮູບລີ້ນ; ການວິເຄາະແມ່ນພຽງແຕ່ອ້າງອີງສຳລັບການດູແລສຸຂະພາບປະຈຳວັນ ບໍ່ແມ່ນການວິນິດໄສ.", "my": "ရှေ့ဓာတ်ပုံအရင်ရိုက်ပါ၊ ပြီးရင် လျှာဓာတ်ပုံရိုက်ပါ; ခွဲခြမ်းစိတ်ဖြာမှုသည် နေ့စဉ်ကျန်းမာရေးစောင့်ရှောက်မှုအတွက် ရည်ညွှန်းချက်သာဖြစ်ပြီး ရောဂါရှာဖွေမှုမဟုတ်ပါ။"
        ],
        "firstcheck.take.face": [
            "zh-CN": "拍正面照", "en": "Take front photo", "th": "ถ่ายรูปด้านหน้า", "vi": "Chụp ảnh mặt trước", "id": "Ambil foto depan", "ms": "Ambil gambar hadapan", "fil": "Kumuha ng front photo", "km": "ថតរូបខាងមុខ", "lo": "ຖ່າຍຮູບດ້ານໜ້າ", "my": "ရှေ့ဓာတ်ပုံရိုက်ပါ"
        ],
        "firstcheck.take.tongue": [
            "zh-CN": "拍舌照", "en": "Take tongue photo", "th": "ถ่ายรูปลิ้น", "vi": "Chụp ảnh lưỡi", "id": "Ambil foto lidah", "ms": "Ambil gambar lidah", "fil": "Kumuha ng tongue photo", "km": "ថតរូបអណ្តាត", "lo": "ຖ່າຍຮູບລີ້ນ", "my": "လျှာဓာတ်ပုံရိုက်ပါ"
        ],
        "firstcheck.submit": [
            "zh-CN": "提交分析", "en": "Submit analysis", "th": "ส่งวิเคราะห์", "vi": "Gửi phân tích", "id": "Kirim analisis", "ms": "Hantar analisis", "fil": "Isumite ang pagsusuri", "km": "ដាក់ស្នើការវិភាគ", "lo": "ສົ່ງການວິເຄາະ", "my": "ခွဲခြမ်းစိတ်ဖြာမှုတင်ပြပါ"
        ],
        "firstcheck.analyzing": [
            "zh-CN": "正在分析…", "en": "Analyzing...", "th": "กำลังวิเคราะห์...", "vi": "Đang phân tích...", "id": "Sedang menganalisis...", "ms": "Sedang menganalisis...", "fil": "Sinusuri...", "km": "កំពុងវិភាគ...", "lo": "ກຳລັງວິເຄາະ...", "my": "ခွဲခြမ်းစိတ်ဖြာနေသည်..."
        ],
        "firstcheck.result": [
            "zh-CN": "今日首检结果", "en": "Today's First Check Result", "th": "ผลการตรวจครั้งแรกวันนี้", "vi": "Kết quả kiểm tra đầu tiên hôm nay", "id": "Hasil pemeriksaan pertama hari ini", "ms": "Keputusan pemeriksaan pertama hari ini", "fil": "Resulta ng unang pagsusuri ngayon", "km": "លទ្ធផលពិនិត្យដំបូងថ្ងៃនេះ", "lo": "ຜົນການກວດຄັ້ງທຳອິດມື້ນີ້", "my": "ယနေ့ ပထမဆုံးစစ်ဆေးမှုရလဒ်"
        ],
        "firstcheck.history": [
            "zh-CN": "历史首检", "en": "Historical First Checks", "th": "ประวัติการตรวจครั้งแรก", "vi": "Lịch sử kiểm tra đầu tiên", "id": "Riwayat pemeriksaan pertama", "ms": "Sejarah pemeriksaan pertama", "fil": "Kasaysayan ng unang pagsusuri", "km": "ប្រវត្តិពិនិត្យដំបូង", "lo": "ປະຫວັດການກວດຄັ້ງທຳອິດ", "my": "ပထမဆုံးစစ်ဆေးမှုမှတ်တမ်း"
        ],
        "firstcheck.none": [
            "zh-CN": "还没有历史首检。", "en": "No historical first checks yet.", "th": "ยังไม่มีประวัติการตรวจครั้งแรก", "vi": "Chưa có lịch sử kiểm tra đầu tiên.", "id": "Belum ada riwayat pemeriksaan pertama.", "ms": "Tiada sejarah pemeriksaan pertama lagi.", "fil": "Wala pang kasaysayan ng unang pagsusuri.", "km": "មិនទាន់មានប្រវត្តិពិនិត្យដំបូងទេ។", "lo": "ຍັງບໍ່ມີປະຫວັດການກວດຄັ້ງທຳອິດ.", "my": "ပထမဆုံးစစ်ဆေးမှုမှတ်တမ်း မရှိသေးပါ။"
        ],
        "medication.eyebrow": [
            "zh-CN": "MEDICATION RECORD",
            "en": "MEDICATION RECORD",
            "th": "บันทึกยา",
            "vi": "NHẬT KÝ THUỐC",
            "id": "CATATAN OBAT",
            "ms": "REKOD UBATAN",
            "fil": "TALAAN NG GAMOT",
            "km": "កំណត់ត្រាថ្នាំ",
            "lo": "ບັນທຶກຢາ",
            "my": "ဆေးမှတ်တမ်း"
        ],
        "medication.title": [
            "zh-CN": "每日用药记录",
            "en": "Daily Medication Record",
            "th": "บันทึกยารายวัน",
            "vi": "Nhật ký thuốc hằng ngày",
            "id": "Catatan Obat Harian",
            "ms": "Rekod Ubat Harian",
            "fil": "Araw-araw na Talaan ng Gamot",
            "km": "កំណត់ត្រាថ្នាំប្រចាំថ្ងៃ",
            "lo": "ບັນທຶກຢາປະຈຳວັນ",
            "my": "နေ့စဉ်ဆေးမှတ်တမ်း"
        ],
        "medication.subtitle": [
            "zh-CN": "按日记录，一天可以记多条；可上传处方自动识别。保存后当天用药提醒自动完成。",
            "en": "Record per day, multiple entries allowed; upload a prescription to auto-extract. Saving completes today's medication reminder.",
            "th": "บันทึกตามวัน บันทึกได้หลายรายการต่อวัน อัปโหลดใบสั่งยาเพื่อสกัดข้อความอัตโนมัติ",
            "vi": "Ghi theo ngày, có thể nhiều lần mỗi ngày; tải đơn thuốc để tự động trích xuất.",
            "id": "Catat per hari, bisa beberapa kali; unggah resep untuk ekstraksi otomatis.",
            "ms": "Rekod mengikut hari, boleh banyak entri; muat naik preskripsi untuk ekstrak automatik.",
            "fil": "Itala kada araw, maraming entry ang posible; mag-upload ng reseta para awtomatikong makuha.",
            "km": "កត់ត្រាតាមថ្ងៃ អាចច្រើនដងក្នុងមួយថ្ងៃ អាចផ្ទុកឡើងវេជ្ជបញ្ជា",
            "lo": "ບັນທຶກຕາມມື້ ບັນທຶກໄດ້ຫຼາຍຄັ້ງ ອັບໂຫຼດໃບສັ່ງຢາເພື່ອອ່ານອັດຕະໂນມັດ",
            "my": "နေ့အလိုက် မှတ်တမ်းတင်ပါ၊ တစ်နေ့ များစွာတင်နိုင်သည်"
        ],
        "medication.noMember": [
            "zh-CN": "还没有成员档案，请先完善资料。",
            "en": "No member profile yet. Please complete your profile first.",
            "th": "ยังไม่มีโปรไฟล์สมาชิก กรุณากรอกข้อมูลก่อน",
            "vi": "Chưa có hồ sơ thành viên. Vui lòng hoàn tất hồ sơ.",
            "id": "Belum ada profil anggota. Lengkapi profil dulu.",
            "ms": "Belum ada profil ahli. Lengkapkan profil dahulu.",
            "fil": "Wala pang profile ng miyembro. Kumpletuhin muna.",
            "km": "មិនទាន់មានប្រវត្តិសមាជិក សូមបំពេញជាមុន",
            "lo": "ຍັງບໍ່ມີໂປຣໄຟລ໌ສະມາຊິກ ກະລຸນາຕື່ມຂໍ້ມູນ",
            "my": "အဖွဲ့ဝင် ပရိုဖိုင် မရှိသေးပါ"
        ],
        "medication.new": [
            "zh-CN": "新增用药记录",
            "en": "New Medication Record",
            "th": "เพิ่มบันทึกยาใหม่",
            "vi": "Thêm nhật ký thuốc",
            "id": "Tambah Catatan Obat",
            "ms": "Tambah Rekod Ubat",
            "fil": "Magdagdag ng Talaan",
            "km": "បន្ថែមកំណត់ត្រាថ្នាំ",
            "lo": "ເພີ່ມບັນທຶກຢາ",
            "my": "ဆေးမှတ်တမ်း အသစ်"
        ],
        "medication.editTime": [
            "zh-CN": "修改日期和时间",
            "en": "Change date and time",
            "th": "แก้ไขวันที่และเวลา",
            "vi": "Đổi ngày và giờ",
            "id": "Ubah tanggal dan waktu",
            "ms": "Tukar tarikh dan masa",
            "fil": "Palitan ang petsa at oras",
            "km": "ប្តូរកាលបរិច្ឆេទ និងពេលវេលា",
            "lo": "ປ່ຽນວັນທີ ແລະ ເວລາ",
            "my": "ရက်စွဲနှင့် အချိန် ပြောင်းရန်"
        ],
        "medication.placeholder": [
            "zh-CN": "吃了什么药（如：氨氯地平 5mg，早餐后）",
            "en": "What did you take? (e.g. Amlodipine 5mg after breakfast)",
            "th": "กินยาอะไร (เช่น แอมโลดิปีน 5 มก. หลังอาหารเช้า)",
            "vi": "Bạn đã uống thuốc gì? (ví dụ: Amlodipine 5mg sau ăn sáng)",
            "id": "Obat apa? (mis. Amlodipine 5mg setelah sarapan)",
            "ms": "Ubat apa? (cth. Amlodipine 5mg selepas sarapan)",
            "fil": "Anong gamot? (hal. Amlodipine 5mg pagkatapos kumain)",
            "km": "ថ្នាំអ្វី (ឧ. Amlodipine 5mg បន្ទាប់ពីអាហារពេលព្រឹក)",
            "lo": "ກິນຢາຫຍັງ (ເຊັ່ນ Amlodipine 5mg ຫຼັງອາຫານເຊົ້າ)",
            "my": "ဘယ်ဆေးသောက်ခဲ့သည် (ဥပမာ Amlodipine 5mg)"
        ],
        "medication.uploaded": [
            "zh-CN": "已上传",
            "en": "Uploaded",
            "th": "อัปโหลดแล้ว",
            "vi": "Đã tải lên",
            "id": "Sudah diunggah",
            "ms": "Telah dimuat naik",
            "fil": "Na-upload na",
            "km": "បានផ្ទុកឡើង",
            "lo": "ອັບໂຫຼດແລ້ວ",
            "my": "အပ်လုဒ်တင်ပြီး"
        ],
        "medication.notParsed": [
            "zh-CN": "未识别文字",
            "en": "no text extracted",
            "th": "ไม่มีข้อความที่สกัดได้",
            "vi": "không trích xuất được chữ",
            "id": "teks tidak terbaca",
            "ms": "teks tidak diekstrak",
            "fil": "walang tekstong nakuha",
            "km": "មិនអាចអានអត្ថបទ",
            "lo": "ອ່ານຂໍ້ຄວາມບໍ່ໄດ້",
            "my": "စာသား မထုတ်နိုင်ပါ"
        ],
        "medication.parsed": [
            "zh-CN": "处方已解析",
            "en": "prescription extracted",
            "th": "สกัดใบสั่งยาแล้ว",
            "vi": "đã trích xuất đơn thuốc",
            "id": "resep sudah diekstrak",
            "ms": "preskripsi telah diekstrak",
            "fil": "nakuha ang reseta",
            "km": "បានអានវេជ្ជបញ្ជា",
            "lo": "ອ່ານໃບສັ່ງຢາແລ້ວ",
            "my": "ဆေးညွှန်း ထုတ်ပြီး"
        ],
        "medication.uploading": [
            "zh-CN": "正在上传…",
            "en": "Uploading…",
            "th": "กำลังอัปโหลด…",
            "vi": "Đang tải lên…",
            "id": "Mengunggah…",
            "ms": "Memuat naik…",
            "fil": "Nag-a-upload…",
            "km": "កំពុងផ្ទុកឡើង…",
            "lo": "ກຳລັງອັບໂຫຼດ…",
            "my": "အပ်လုဒ်တင်နေသည်…"
        ],
        "medication.upload": [
            "zh-CN": "上传处方图片 / 文档（自动解析）",
            "en": "Upload prescription image / document (auto-extract)",
            "th": "อัปโหลดรูปภาพ/เอกสารใบสั่งยา (สกัดอัตโนมัติ)",
            "vi": "Tải ảnh/tài liệu đơn thuốc (tự động trích xuất)",
            "id": "Unggah foto/dokumen resep (ekstrak otomatis)",
            "ms": "Muat naik imej/dokumen preskripsi (ekstrak automatik)",
            "fil": "Mag-upload ng larawan/dokumento ng reseta (auto-extract)",
            "km": "ផ្ទុកឡើងរូបភាព/ឯកសារវេជ្ជបញ្ជា",
            "lo": "ອັບໂຫຼດຮູບ/ເອກະສານໃບສັ່ງຢາ",
            "my": "ဆေးညွှန်း ပုံ/စာရွက် အပ်လုဒ်တင်ရန်"
        ],
        "medication.saving": [
            "zh-CN": "正在保存…",
            "en": "Saving…",
            "th": "กำลังบันทึก…",
            "vi": "Đang lưu…",
            "id": "Menyimpan…",
            "ms": "Menyimpan…",
            "fil": "Nagse-save…",
            "km": "កំពុងរក្សាទុក…",
            "lo": "ກຳລັງບັນທຶກ…",
            "my": "သိမ်းဆည်းနေသည်…"
        ],
        "medication.save": [
            "zh-CN": "保存并完成今日用药提醒",
            "en": "Save and complete today's medication reminder",
            "th": "บันทึกและทำเตือนกินยาให้เสร็จ",
            "vi": "Lưu và hoàn tất nhắc uống thuốc hôm nay",
            "id": "Simpan dan selesaikan pengingat obat",
            "ms": "Simpan dan selesaikan peringatan ubat",
            "fil": "I-save at tapusin ang paalala",
            "km": "រក្សាទុក និងបញ្ចប់ការរំលឹកថ្នាំថ្ងៃនេះ",
            "lo": "ບັນທຶກ ແລະ ສຳເລັດການເຕືອນກິນຢາມື້ນີ້",
            "my": "သိမ်းပြီး ယနေ့ဆေးသတိပေးချက် ပြီးစီးရန်"
        ],
        "medication.records": [
            "zh-CN": "用药记录",
            "en": "Medication Records",
            "th": "บันทึกยา",
            "vi": "Nhật ký thuốc",
            "id": "Catatan Obat",
            "ms": "Rekod Ubat",
            "fil": "Mga Talaan ng Gamot",
            "km": "កំណត់ត្រាថ្នាំ",
            "lo": "ບັນທຶກຢາ",
            "my": "ဆေးမှတ်တမ်းများ"
        ],
        "medication.countUnit": [
            "zh-CN": "条",
            "en": "entries",
            "th": "รายการ",
            "vi": "mục",
            "id": "entri",
            "ms": "entri",
            "fil": "entry",
            "km": "កំណត់ត្រា",
            "lo": "ລາຍການ",
            "my": "ခု"
        ],
        "medication.empty": [
            "zh-CN": "还没有用药记录。上方填写后保存即可，一天可以记录多次。",
            "en": "No medication records yet. Fill in above and save; you can record multiple times a day.",
            "th": "ยังไม่มีบันทึกยา กรอกด้านบนแล้วบันทึก บันทึกได้หลายครั้งต่อวัน",
            "vi": "Chưa có nhật ký thuốc. Điền phía trên rồi lưu; có thể ghi nhiều lần mỗi ngày.",
            "id": "Belum ada catatan obat. Isi di atas lalu simpan; bisa beberapa kali sehari.",
            "ms": "Belum ada rekod ubat. Isi di atas dan simpan; boleh banyak kali sehari.",
            "fil": "Wala pang talaan. Punan sa itaas at i-save; maraming beses kada araw.",
            "km": "មិនទាន់មានកំណត់ត្រាថ្នាំ សូមបំពេញខាងលើ",
            "lo": "ຍັງບໍ່ມີບັນທຶກຢາ ຕື່ມຂ້າງເທິງແລ້ວບັນທຶກ",
            "my": "ဆေးမှတ်တမ်း မရှိသေးပါ"
        ],
        "medication.uploadedPrescription": [
            "zh-CN": "（已上传处方）",
            "en": "(prescription uploaded)",
            "th": "(อัปโหลดใบสั่งยาแล้ว)",
            "vi": "(đã tải đơn thuốc)",
            "id": "(resep diunggah)",
            "ms": "(preskripsi dimuat naik)",
            "fil": "(na-upload ang reseta)",
            "km": "(បានផ្ទុកវេជ្ជបញ្ជា)",
            "lo": "(ອັບໂຫຼດໃບສັ່ງຢາແລ້ວ)",
            "my": "(ဆေးညွှန်း အပ်လုဒ်တင်ပြီး)"
        ],
        "medication.deleteTitle": [
            "zh-CN": "删除这条用药记录？",
            "en": "Delete this medication record?",
            "th": "ลบบันทึกยานี้หรือไม่",
            "vi": "Xóa nhật ký thuốc này?",
            "id": "Hapus catatan obat ini?",
            "ms": "Padam rekod ubat ini?",
            "fil": "Burahin ang talaang ito?",
            "km": "លុបកំណត់ត្រាថ្នាំនេះ?",
            "lo": "ລຶບບັນທຶກຢານີ້?",
            "my": "ဤဆေးမှတ်တမ်းကို ဖျက်မလား?"
        ],
        "medication.deleteMessage": [
            "zh-CN": "删除后不可恢复。",
            "en": "This cannot be undone.",
            "th": "ไม่สามารถกู้คืนได้",
            "vi": "Không thể khôi phục.",
            "id": "Tidak dapat dikembalikan.",
            "ms": "Tidak boleh dipulihkan.",
            "fil": "Hindi na maibabalik.",
            "km": "មិនអាចស្តារឡើងវិញ",
            "lo": "ກູ້ຄືນບໍ່ໄດ້",
            "my": "ပြန်လည် မရနိုင်ပါ"
        ],
        "medication.loadFailed": [
            "zh-CN": "加载失败",
            "en": "Failed to load",
            "th": "โหลดไม่สำเร็จ",
            "vi": "Tải thất bại",
            "id": "Gagal memuat",
            "ms": "Gagal memuatkan",
            "fil": "Nabigong i-load",
            "km": "ផ្ទុកបរាជ័យ",
            "lo": "ໂຫຼດບໍ່ສຳເລັດ",
            "my": "ဖွင့်၍ မရပါ"
        ],
        "medication.needContent": [
            "zh-CN": "请填写用药内容或上传处方",
            "en": "Enter medication details or upload a prescription",
            "th": "กรอกรายละเอียดยาหรืออัปโหลดใบสั่งยา",
            "vi": "Nhập nội dung thuốc hoặc tải đơn thuốc",
            "id": "Isi detail obat atau unggah resep",
            "ms": "Isi butiran ubat atau muat naik preskripsi",
            "fil": "Ilagay ang detalye o mag-upload ng reseta",
            "km": "សូមបំពេញព័ត៌មានថ្នាំ ឬផ្ទុកវេជ្ជបញ្ជា",
            "lo": "ຕື່ມຂໍ້ມູນຢາ ຫຼື ອັບໂຫຼດໃບສັ່ງຢາ",
            "my": "ဆေးအချက်အလက် ဖြည့်ပါ သို့မဟုတ် ဆေးညွှန်း အပ်လုဒ်တင်ပါ"
        ],
        "medication.savedWithReminder": [
            "zh-CN": "已保存，今日用药提醒已完成",
            "en": "Saved; today's medication reminder is complete",
            "th": "บันทึกแล้ว การเตือนกินยวันนี้เสร็จสิ้น",
            "vi": "Đã lưu; nhắc uống thuốc hôm nay đã hoàn tất",
            "id": "Tersimpan; pengingat obat hari ini selesai",
            "ms": "Disimpan; peringatan ubat hari ini selesai",
            "fil": "Na-save; tapos na ang paalala",
            "km": "រក្សាទុករួច ការរំលឹកថ្នាំថ្ងៃនេះបានបញ្ចប់",
            "lo": "ບັນທຶກແລ້ວ ການເຕືອນກິນຢາມື້ນີ້ສຳເລັດ",
            "my": "သိမ်းပြီး၊ ယနေ့ဆေးသတိပေးချက် ပြီးစီး"
        ],
        "medication.saved": [
            "zh-CN": "用药记录已保存",
            "en": "Medication record saved",
            "th": "บันทึกยาแล้ว",
            "vi": "Đã lưu nhật ký thuốc",
            "id": "Catatan obat tersimpan",
            "ms": "Rekod ubat disimpan",
            "fil": "Na-save ang talaan",
            "km": "បានរក្សាទុកកំណត់ត្រាថ្នាំ",
            "lo": "ບັນທຶກຢາແລ້ວ",
            "my": "ဆေးမှတ်တမ်း သိမ်းပြီး"
        ],
        "medication.deleted": [
            "zh-CN": "已删除",
            "en": "Deleted",
            "th": "ลบแล้ว",
            "vi": "Đã xóa",
            "id": "Dihapus",
            "ms": "Dipadam",
            "fil": "Nabura na",
            "km": "បានលុប",
            "lo": "ລຶບແລ້ວ",
            "my": "ဖျက်ပြီး"
        ],
        "medication.uploadFailed": [
            "zh-CN": "上传失败",
            "en": "Upload failed",
            "th": "อัปโหลดไม่สำเร็จ",
            "vi": "Tải lên thất bại",
            "id": "Unggah gagal",
            "ms": "Muat naik gagal",
            "fil": "Nabigong mag-upload",
            "km": "ផ្ទុកឡើងបរាជ័យ",
            "lo": "ອັບໂຫຼດບໍ່ສຳເລັດ",
            "my": "အပ်လုဒ် မအောင်မြင်ပါ"
        ],
        "medication.uploadedParsing": [
            "zh-CN": "已上传，正在后台解析",
            "en": "Uploaded; extracting in background",
            "th": "อัปโหลดแล้ว กำลังสกัดข้อความเบื้องหลัง",
            "vi": "Đã tải lên; đang trích xuất nền",
            "id": "Terunggah; mengekstrak di latar",
            "ms": "Dimuat naik; mengekstrak di latar",
            "fil": "Na-upload; kinukuha sa background",
            "km": "ផ្ទុករួច កំពុងអាននៅផ្ទៃខាងក្រោយ",
            "lo": "ອັບໂຫຼດແລ້ວ ກຳລັງອ່ານຢູ່ເບື້ອງຫຼັງ",
            "my": "အပ်လုဒ်တင်ပြီး၊ နောက်ခံတွင် ထုတ်ယူနေသည်"
        ],
        "medication.parseFailed": [
            "zh-CN": "处方未能识别文字，可手动填写",
            "en": "Could not extract text from the prescription; please fill in manually",
            "th": "ไม่สามารถสกัดข้อความจากใบสั่งยา กรุณากรอกเอง",
            "vi": "Không trích xuất được chữ từ đơn thuốc; vui lòng nhập tay",
            "id": "Tidak dapat mengekstrak teks; isi manual",
            "ms": "Tidak dapat mengekstrak teks; isi manual",
            "fil": "Hindi makuha ang teksto; manu-manong ilagay",
            "km": "មិនអាចអានអត្ថបទ សូមបំពេញដោយដៃ",
            "lo": "ອ່ານຂໍ້ຄວາມບໍ່ໄດ້ ກະລຸນາຕື່ມດ້ວຍມື",
            "my": "စာသား မထုတ်နိုင်ပါ၊ ကိုယ်တိုင်ဖြည့်ပါ"
        ],
        "common.confirm": [
            "zh-CN": "确定",
            "en": "OK",
            "th": "ตกลง",
            "vi": "Đồng ý",
            "id": "OK",
            "ms": "OK",
            "fil": "OK",
            "km": "យល់ព្រម",
            "lo": "ຕົກລົງ",
            "my": "အိုကေ"
        ],
        "medication.entryTrailing": [
            "zh-CN": "按日记录 / 上传处方",
            "en": "Daily log / upload prescription",
            "th": "บันทึกรายวัน / อัปโหลดใบสั่งยา",
            "vi": "Ghi theo ngày / tải đơn thuốc",
            "id": "Catatan harian / unggah resep",
            "ms": "Rekod harian / muat preskripsi",
            "fil": "Pang-araw-araw / mag-upload ng reseta",
            "km": "កត់ត្រាប្រចាំថ្ងៃ / ផ្ទុកវេជ្ជបញ្ជា",
            "lo": "ບັນທຶກປະຈຳວັນ / ອັບໂຫຼດໃບສັ່ງຢາ",
            "my": "နေ့စဉ် / ဆေးညွှန်း အပ်လုဒ်"
        ],
        "common.reload": [
            "zh-CN": "重新加载",
            "en": "Reload",
            "th": "โหลดใหม่",
            "vi": "Tải lại",
            "id": "Muat ulang",
            "ms": "Muat semula",
            "fil": "I-reload",
            "km": "ផ្ទុកឡើងវិញ",
            "lo": "ໂຫຼດຄືນໃໝ່",
            "my": "ပြန်ဖွင့်"
        ],
        "consult.title": [
            "zh-CN": "咨询会话",
            "en": "Consultation",
            "th": "บทสนทนาคำปรึกษา",
            "vi": "Hội thoại tư vấn",
            "id": "Sesi Konsultasi",
            "ms": "Sesi Perundingan",
            "fil": "Konsultasyon",
            "km": "ការពិគ្រោះយោបល់",
            "lo": "ການປຶກສາ",
            "my": "အတိုင်ပင်ခံ စကားဝိုင်း"
        ],
        "consult.eyebrow.user": [
            "zh-CN": "CONSULTATION",
            "en": "CONSULTATION",
            "th": "คำปรึกษา",
            "vi": "TƯ VẤN",
            "id": "KONSULTASI",
            "ms": "PERUNDINGAN",
            "fil": "KONSULTASYON",
            "km": "ការពិគ្រោះ",
            "lo": "ການປຶກສາ",
            "my": "အတိုင်ပင်ခံ"
        ],
        "consult.eyebrow.coach": [
            "zh-CN": "COACH CONSULTATION",
            "en": "COACH CONSULTATION",
            "th": "คำปรึกษาจากโค้ช",
            "vi": "TƯ VẤN TỪ CHUYÊN GIA",
            "id": "KONSULTASI COACH",
            "ms": "PERUNDINGAN COACH",
            "fil": "KONSULTASYON NG COACH",
            "km": "ការពិគ្រោះដោយអ្នកប្រឹក្សា",
            "lo": "ການປຶກສາໂດຍຄູຝຶກ",
            "my": "နည်းပြ အတိုင်ပင်ခံ"
        ],
        "consult.subtitle.user": [
            "zh-CN": "与康养师沟通",
            "en": "Chat with your coach",
            "th": "พูดคุยกับโค้ช",
            "vi": "Trò chuyện với chuyên gia",
            "id": "Berkomunikasi dengan coach",
            "ms": "Berbual dengan coach",
            "fil": "Makipag-usap sa coach",
            "km": "ទំនាក់ទំនងជាមួយអ្នកប្រឹក្សា",
            "lo": "ສື່ສານກັບຄູຝຶກ",
            "my": "နည်းပြနှင့် ဆက်သွယ်ရန်"
        ],
        "consult.subtitle.coach": [
            "zh-CN": "康养师回复",
            "en": "Coach replies",
            "th": "การตอบกลับของโค้ช",
            "vi": "Phản hồi của chuyên gia",
            "id": "Balasan coach",
            "ms": "Balasan coach",
            "fil": "Tugon ng coach",
            "km": "ការឆ្លើយតបរបស់អ្នកប្រឹក្សា",
            "lo": "ການຕອບກັບຂອງຄູຝຶກ",
            "my": "နည်းပြ၏ အကြောင်းပြန်ချက်"
        ],
        "consult.empty": [
            "zh-CN": "还没有消息，先打个招呼吧。",
            "en": "No messages yet. Say hello first.",
            "th": "ยังไม่มีข้อความ ทักทายก่อนได้เลย",
            "vi": "Chưa có tin nhắn. Hãy chào trước nhé.",
            "id": "Belum ada pesan. Sapa dulu.",
            "ms": "Belum ada mesej. Sapa dahulu.",
            "fil": "Wala pang mensahe. Mag-hello muna.",
            "km": "មិនទាន់មានសារ សូមសួស្តីជាមុន",
            "lo": "ຍັງບໍ່ມີຂໍ້ຄວາມ ທັກທາຍກ່ອນ",
            "my": "စာ မရှိသေးပါ၊ အရင် နှုတ်ဆက်ပါ"
        ],
        "consult.loading": [
            "zh-CN": "正在加载消息…",
            "en": "Loading messages…",
            "th": "กำลังโหลดข้อความ…",
            "vi": "Đang tải tin nhắn…",
            "id": "Memuat pesan…",
            "ms": "Memuatkan mesej…",
            "fil": "Naglo-load ng mensahe…",
            "km": "កំពុងផ្ទុកសារ…",
            "lo": "ກຳລັງໂຫຼດຂໍ້ຄວາມ…",
            "my": "စာများ ဖွင့်နေသည်…"
        ],
        "consult.missing": [
            "zh-CN": "缺少会话信息，请返回重新进入",
            "en": "Missing conversation info. Please go back and re-enter.",
            "th": "ไม่มีข้อมูลบทสนทนา กรุณากลับและเข้าใหม่",
            "vi": "Thiếu thông tin hội thoại. Vui lòng quay lại và vào lại.",
            "id": "Info sesi tidak ada. Kembali dan masuk lagi.",
            "ms": "Maklumat sesi tiada. Kembali dan masuk semula.",
            "fil": "Kulang ang info. Bumalik at pumasok muli.",
            "km": "ខ្វះព័ត៌មានសន្ទនា សូមត្រឡប់ក្រោយ",
            "lo": "ຂາດຂໍ້ມູນການສົນທະນາ ກະລຸນາກັບໄປ",
            "my": "စကားဝိုင်း အချက်အလက် မရှိပါ"
        ],
        "consult.missingSend": [
            "zh-CN": "缺少会话信息，无法发送",
            "en": "Missing conversation info; cannot send.",
            "th": "ไม่มีข้อมูลบทสนทนา ไม่สามารถส่งได้",
            "vi": "Thiếu thông tin hội thoại; không gửi được.",
            "id": "Info sesi tidak ada; tidak bisa kirim.",
            "ms": "Maklumat sesi tiada; tidak boleh hantar.",
            "fil": "Kulang ang info; hindi makapagpadala.",
            "km": "ខ្វះព័ត៌មានសន្ទនា មិនអាចផ្ញើបាន",
            "lo": "ຂາດຂໍ້ມູນການສົນທະນາ ສົ່ງບໍ່ໄດ້",
            "my": "စကားဝိုင်း အချက်အလက် မရှိ၊ မပို့နိုင်ပါ"
        ],
        "consult.emptyDetail": [
            "zh-CN": "会话内容为空，请稍后重试",
            "en": "Conversation is empty. Please try again later.",
            "th": "บทสนทนาว่างเปล่า กรุณาลองใหม่ภายหลัง",
            "vi": "Hội thoại trống. Vui lòng thử lại sau.",
            "id": "Sesi kosong. Coba lagi nanti.",
            "ms": "Sesi kosong. Cuba lagi nanti.",
            "fil": "Walang laman ang usapan. Subukan muli mamaya.",
            "km": "សន្ទនាទទេ សូមព្យាយាមម្ដងទៀត",
            "lo": "ການສົນທະນາຫວ່າງເປົ່າ ກະລຸນາລອງໃໝ່",
            "my": "စကားဝိုင်း ဗလာဖြစ်နေသည်"
        ],
        "consult.finalAdvice": [
            "zh-CN": "最终建议",
            "en": "Final advice",
            "th": "คำแนะนำสุดท้าย",
            "vi": "Khuyến nghị cuối",
            "id": "Saran akhir",
            "ms": "Nasihat akhir",
            "fil": "Panghuling payo",
            "km": "ការណែនាំចុងក្រោយ",
            "lo": "ຄຳແນະນຳສຸດທ້າຍ",
            "my": "နောက်ဆုံး အကြံပြုချက်"
        ],
        "consult.placeholder": [
            "zh-CN": "输入消息…",
            "en": "Type a message…",
            "th": "พิมพ์ข้อความ…",
            "vi": "Nhập tin nhắn…",
            "id": "Ketik pesan…",
            "ms": "Taip mesej…",
            "fil": "Mag-type ng mensahe…",
            "km": "វាយសារ…",
            "lo": "ພິມຂໍ້ຄວາມ…",
            "my": "စာ ရိုက်ထည့်ပါ…"
        ],
        "consult.status.open": [
            "zh-CN": "进行中",
            "en": "Open",
            "th": "กำลังดำเนินการ",
            "vi": "Đang mở",
            "id": "Berlangsung",
            "ms": "Sedang berjalan",
            "fil": "Buo pa",
            "km": "កំពុងដំណើរការ",
            "lo": "ກຳລັງດຳເນີນ",
            "my": "ဆောင်ရွက်နေဆဲ"
        ],
        "consult.status.pending": [
            "zh-CN": "待回复",
            "en": "Awaiting reply",
            "th": "รอการตอบกลับ",
            "vi": "Chờ phản hồi",
            "id": "Menunggu balasan",
            "ms": "Menunggu balasan",
            "fil": "Naghihintay ng tugon",
            "km": "រង់ចាំការឆ្លើយតប",
            "lo": "ລໍຖ້າການຕອບກັບ",
            "my": "အကြောင်းပြန်ရန် စောင့်ဆဲ"
        ],
        "consult.status.inProgress": [
            "zh-CN": "处理中",
            "en": "In progress",
            "th": "กำลังดำเนินการ",
            "vi": "Đang xử lý",
            "id": "Sedang diproses",
            "ms": "Sedang diproses",
            "fil": "Ginagawa pa",
            "km": "កំពុងដោះស្រាយ",
            "lo": "ກຳລັງດຳເນີນການ",
            "my": "ဆောင်ရွက်နေဆဲ"
        ],
        "consult.status.closed": [
            "zh-CN": "已结束",
            "en": "Closed",
            "th": "สิ้นสุดแล้ว",
            "vi": "Đã kết thúc",
            "id": "Selesai",
            "ms": "Tamat",
            "fil": "Sarado na",
            "km": "បានបញ្ចប់",
            "lo": "ສິ້ນສຸດແລ້ວ",
            "my": "ပြီးဆုံးပြီ"
        ],
        "consult.status.cancelled": [
            "zh-CN": "已取消",
            "en": "Cancelled",
            "th": "ยกเลิกแล้ว",
            "vi": "Đã hủy",
            "id": "Dibatalkan",
            "ms": "Dibatalkan",
            "fil": "Kinansela",
            "km": "បានបោះបង់",
            "lo": "ຍົກເລີກແລ້ວ",
            "my": "ပယ်ဖျက်ပြီး"
        ],
        "extraMetric.eyebrow": [
            "zh-CN": "HEALTH METRIC",
            "en": "HEALTH METRIC",
            "th": "ตัวชี้วัดสุขภาพ",
            "vi": "CHỈ SỐ SỨC KHỎE",
            "id": "METRIK KESEHATAN",
            "ms": "METRIK KESIHATAN",
            "fil": "METRIK NG KALUSUGAN",
            "km": "សូចនាករសុខភាព",
            "lo": "ຕົວຊີ້ວັດສຸຂະພາບ",
            "my": "ကျန်းမာရေး ညွှန်ကိန်း"
        ],
        "extraMetric.titleSuffix": [
            "zh-CN": " 详情",
            "en": " details",
            "th": " รายละเอียด",
            "vi": " chi tiết",
            "id": " detail",
            "ms": " butiran",
            "fil": " detalye",
            "km": " លម្អិត",
            "lo": " ລາຍລະອຽດ",
            "my": " အသေးစိတ်"
        ],
        "extraMetric.subtitle": [
            "zh-CN": "数据来自号码/智能穿戴设备同步到档案的指标记录，仅作健康趋势参考。",
            "en": "Data comes from device records synced to your profile; for trend reference only.",
            "th": "ข้อมูลจากอุปกรณ์ที่ซิงค์เข้าประวัติ ใช้เพื่อดูแนวโน้มเท่านั้น",
            "vi": "Dữ liệu từ thiết bị đã đồng bộ vào hồ sơ; chỉ để tham khảo xu hướng.",
            "id": "Data dari perangkat yang tersinkron ke profil; hanya referensi tren.",
            "ms": "Data daripada peranti yang disegerakkan ke profil; rujukan trend sahaja.",
            "fil": "Mula sa device na naka-sync sa profile; para sa trend lang.",
            "km": "ទិន្នន័យពីឧបករណ៍ដែលភ្ជាប់ទៅប្រវត្តិ សម្រាប់មើលនិន្នាការប៉ុណ្ណោះ",
            "lo": "ຂໍ້ມູນຈາກອຸປະກອນທີ່ຊິງຄ໌ເຂົ້າໂປຣໄຟລ໌ ເພື່ອເບິ່ງແນວໂນ້ມ",
            "my": "ပရိုဖိုင်သို့ ချိတ်ဆက်ထားသော စက်မှ ဒေတာ၊ လမ်းကြောင်း ကြည့်ရန်သာ"
        ],
        "extraMetric.noData": [
            "zh-CN": "暂无该指标记录",
            "en": "No records for this metric",
            "th": "ยังไม่มีข้อมูลตัวชี้วัดนี้",
            "vi": "Chưa có dữ liệu cho chỉ số này",
            "id": "Belum ada data metrik ini",
            "ms": "Belum ada rekod metrik ini",
            "fil": "Wala pang talaan para dito",
            "km": "មិនទាន់មានទិន្នន័យសូចនាករនេះ",
            "lo": "ຍັງບໍ່ມີຂໍ້ມູນຕົວຊີ້ວັດນີ້",
            "my": "ဤညွှန်ကိန်း မှတ်တမ်း မရှိပါ"
        ],
        "extraMetric.latestAt": [
            "zh-CN": "最新记录",
            "en": "Latest",
            "th": "ล่าสุด",
            "vi": "Mới nhất",
            "id": "Terbaru",
            "ms": "Terkini",
            "fil": "Pinakabago",
            "km": "ចុងក្រោយ",
            "lo": "ຫຼ້າສຸດ",
            "my": "နောက်ဆုံး"
        ],
        "extraMetric.count": [
            "zh-CN": "记录数",
            "en": "Records",
            "th": "จำนวน",
            "vi": "Số bản ghi",
            "id": "Jumlah",
            "ms": "Bilangan",
            "fil": "Bilang",
            "km": "ចំនួន",
            "lo": "ຈຳນວນ",
            "my": "အရေအတွက်"
        ],
        "extraMetric.avg": [
            "zh-CN": "平均",
            "en": "Avg",
            "th": "เฉลี่ย",
            "vi": "TB",
            "id": "Rata-rata",
            "ms": "Purata",
            "fil": "Avg",
            "km": "មធ្យម",
            "lo": "ສະເລ່ຍ",
            "my": "ပျမ်းမျှ"
        ],
        "extraMetric.min": [
            "zh-CN": "最低",
            "en": "Min",
            "th": "ต่ำสุด",
            "vi": "Thấp nhất",
            "id": "Terendah",
            "ms": "Terendah",
            "fil": "Pinakamababa",
            "km": "ទាបបំផុត",
            "lo": "ຕ່ຳສຸດ",
            "my": "အနိမ့်ဆုံး"
        ],
        "extraMetric.max": [
            "zh-CN": "最高",
            "en": "Max",
            "th": "สูงสุด",
            "vi": "Cao nhất",
            "id": "Tertinggi",
            "ms": "Tertinggi",
            "fil": "Pinakamataas",
            "km": "ខ្ពស់បំផុត",
            "lo": "ສູງສຸດ",
            "my": "အမြင့်ဆုံး"
        ],
        "extraMetric.note": [
            "zh-CN": "说明：该指标来自穿戴设备/档案记录，异常或持续变化请咨询医生。",
            "en": "Note: this metric comes from wearable/profile records; consult a doctor for abnormal or persistent changes.",
            "th": "หมายเหตุ: ข้อมูลจากอุปกรณ์/ประวัติ หากผิดปกติหรือเปลี่ยนต่อเนื่องควรปรึกษาแพทย์",
            "vi": "Lưu ý: chỉ số từ thiết bị/hồ sơ; bất thường hoặc thay đổi kéo dài nên hỏi bác sĩ.",
            "id": "Catatan: dari perangkat/profil; jika abnormal atau berubah terus, konsultasi dokter.",
            "ms": "Nota: daripada peranti/profil; jika luar biasa, rujuk doktor.",
            "fil": "Paalala: mula sa device/profile; kumonsulta sa doktor kung abnormal.",
            "km": "ចំណាំ៖ ទិន្នន័យពីឧបករណ៍/ប្រវត្តិ ប្រសិនបើមិនប្រក្រតី សូមពិគ្រោះវេជ្ជបណ្ឌិត",
            "lo": "ໝາຍເຫດ: ຂໍ້ມູນຈາກອຸປະກອນ/ໂປຣໄຟລ໌ ຖ້າຜິດປົກກະຕິ ໃຫ້ປຶກສາໝໍ",
            "my": "မှတ်ချက်- စက်/ပရိုဖိုင်မှ ဒေတာ၊ ပုံမှန်မဟုတ်ပါက ဆရာဝန်နှင့် တိုင်ပင်"
        ],
        "extraMetric.rawTitle": [
            "zh-CN": "原始记录",
            "en": "Raw record",
            "th": "บันทึกต้นฉบับ",
            "vi": "Bản ghi gốc",
            "id": "Catatan asli",
            "ms": "Rekod asal",
            "fil": "Orihinal na talaan",
            "km": "កំណត់ត្រាដើម",
            "lo": "ບັນທຶກຕົ້ນສະບັບ",
            "my": "မူရင်း မှတ်တမ်း"
        ],
        "extraMetric.noMember": [
            "zh-CN": "未登录，无法读取指标",
            "en": "Not signed in; cannot read metrics.",
            "th": "ยังไม่เข้าสู่ระบบ ไม่สามารถอ่านข้อมูลได้",
            "vi": "Chưa đăng nhập; không đọc được chỉ số.",
            "id": "Belum masuk; tidak bisa membaca metrik.",
            "ms": "Belum log masuk; tidak boleh baca metrik.",
            "fil": "Hindi naka-log in; hindi mabasa.",
            "km": "មិនបានចូល មិនអាចអានបាន",
            "lo": "ຍັງບໍ່ເຂົ້າລະບົບ ອ່ານບໍ່ໄດ້",
            "my": "လော့ဂ်အင် မဝင်ရသေးပါ"
        ],
        "extraMetric.loadFailed": [
            "zh-CN": "读取失败",
            "en": "Failed to load",
            "th": "อ่านไม่สำเร็จ",
            "vi": "Đọc thất bại",
            "id": "Gagal membaca",
            "ms": "Gagal membaca",
            "fil": "Nabigong basahin",
            "km": "អានបរាជ័យ",
            "lo": "ອ່ານບໍ່ສຳເລັດ",
            "my": "ဖတ်၍ မရပါ"
        ],
        "extraMetric.label.met": [
            "zh-CN": "梅脱 MET",
            "en": "MET",
            "th": "MET",
            "vi": "MET",
            "id": "MET",
            "ms": "MET",
            "fil": "MET",
            "km": "MET",
            "lo": "MET",
            "my": "MET"
        ],
        "extraMetric.label.glucose": [
            "zh-CN": "血糖",
            "en": "Blood glucose",
            "th": "น้ำตาลในเลือด",
            "vi": "Đường huyết",
            "id": "Gula darah",
            "ms": "Gula darah",
            "fil": "Asukal sa dugo",
            "km": "ជាតិស្ករក្នុងឈាម",
            "lo": "ນ້ຳຕານໃນເລືອດ",
            "my": "သွေးတွင်း သကြား"
        ],
        "extraMetric.label.eda": [
            "zh-CN": "皮电 EDA",
            "en": "Skin conductance",
            "th": "การนำไฟฟ้าผิวหนัง",
            "vi": "Độ dẫn điện da",
            "id": "Konduktansi kulit",
            "ms": "Konduktans kulit",
            "fil": "Skin conductance",
            "km": "ចរន្តអគ្គិសនីស្បែក",
            "lo": "ການນຳໄຟຜິວໜັງ",
            "my": "အရေပြား လျှပ်စီး"
        ],
        "extraMetric.label.body_fat": [
            "zh-CN": "体脂率",
            "en": "Body fat",
            "th": "ไขมันในร่างกาย",
            "vi": "Tỷ lệ mỡ",
            "id": "Lemak tubuh",
            "ms": "Lemak badan",
            "fil": "Taba ng katawan",
            "km": "ខ្លាញ់ក្នុងខ្លួន",
            "lo": "ໄຂມັນໃນຮ່າງກາຍ",
            "my": "ခန္ဓာကိုယ် အဆီ"
        ],
        "extraMetric.label.body_water": [
            "zh-CN": "体水分",
            "en": "Body water",
            "th": "น้ำในร่างกาย",
            "vi": "Nước cơ thể",
            "id": "Air tubuh",
            "ms": "Air badan",
            "fil": "Tubig sa katawan",
            "km": "ទឹកក្នុងខ្លួន",
            "lo": "ນ້ຳໃນຮ່າງກາຍ",
            "my": "ခန္ဓာကိုယ် ရေ"
        ],
        "extraMetric.label.muscle_mass": [
            "zh-CN": "肌肉量",
            "en": "Muscle mass",
            "th": "มวลกล้ามเนื้อ",
            "vi": "Khối lượng cơ",
            "id": "Massa otot",
            "ms": "Jisim otot",
            "fil": "Mass ng kalamnan",
            "km": "ម៉ាសសាច់ដុំ",
            "lo": "ມວນກ້າມເນື້ອ",
            "my": "ကြွက်သား ထုထည်"
        ],
        "extraMetric.label.bone_mass": [
            "zh-CN": "骨量",
            "en": "Bone mass",
            "th": "มวลกระดูก",
            "vi": "Khối lượng xương",
            "id": "Massa tulang",
            "ms": "Jisim tulang",
            "fil": "Mass ng buto",
            "km": "ម៉ាសឆ្អឹង",
            "lo": "ມວນກະດູກ",
            "my": "အရိုး ထုထည်"
        ],
        "extraMetric.label.protein": [
            "zh-CN": "蛋白质",
            "en": "Protein",
            "th": "โปรตีน",
            "vi": "Protein",
            "id": "Protein",
            "ms": "Protein",
            "fil": "Protina",
            "km": "ប្រូតេអ៊ីន",
            "lo": "ໂປຣຕີນ",
            "my": "ပရိုတိန်း"
        ],
        "extraMetric.label.respiratory_rate": [
            "zh-CN": "呼吸率",
            "en": "Respiratory rate",
            "th": "อัตราการหายใจ",
            "vi": "Nhịp thở",
            "id": "Laju napas",
            "ms": "Kadar pernafasan",
            "fil": "Bilis ng paghinga",
            "km": "អត្រាដកដង្ហើម",
            "lo": "ອັດຕາການຫາຍໃຈ",
            "my": "အသက်ရှူ နှုန်း"
        ],
        "extraMetric.label.sleep_apnea": [
            "zh-CN": "睡眠呼吸暂停",
            "en": "Sleep apnea",
            "th": "หยุดหายใจขณะหลับ",
            "vi": "Ngưng thở khi ngủ",
            "id": "Apnea tidur",
            "ms": "Apnea tidur",
            "fil": "Sleep apnea",
            "km": "ដកដង្ហើមឈប់ពេលគេង",
            "lo": "ຫາຍໃຈຢຸດຕອນນອນ",
            "my": "အိပ်စဉ် အသက်ရှူရပ်"
        ],
        "extraMetric.label.ecg": [
            "zh-CN": "心电记录",
            "en": "ECG record",
            "th": "บันทึกคลื่นไฟฟ้าหัวใจ",
            "vi": "Bản ghi ECG",
            "id": "Rekaman EKG",
            "ms": "Rekod ECG",
            "fil": "ECG record",
            "km": "កំណត់ត្រាអេស៊ីជី",
            "lo": "ບັນທຶກ ECG",
            "my": "ECG မှတ်တမ်း"
        ],
        "extraMetric.unit.met": [
            "zh-CN": "MET",
            "en": "MET",
            "th": "MET",
            "vi": "MET",
            "id": "MET",
            "ms": "MET",
            "fil": "MET",
            "km": "MET",
            "lo": "MET",
            "my": "MET"
        ],
        "extraMetric.unit.glucose": [
            "zh-CN": "mmol/L",
            "en": "mmol/L",
            "th": "mmol/L",
            "vi": "mmol/L",
            "id": "mmol/L",
            "ms": "mmol/L",
            "fil": "mmol/L",
            "km": "mmol/L",
            "lo": "mmol/L",
            "my": "mmol/L"
        ],
        "extraMetric.unit.eda": [
            "zh-CN": "µS",
            "en": "µS",
            "th": "µS",
            "vi": "µS",
            "id": "µS",
            "ms": "µS",
            "fil": "µS",
            "km": "µS",
            "lo": "µS",
            "my": "µS"
        ],
        "extraMetric.unit.body_fat": [
            "zh-CN": "%",
            "en": "%",
            "th": "%",
            "vi": "%",
            "id": "%",
            "ms": "%",
            "fil": "%",
            "km": "%",
            "lo": "%",
            "my": "%"
        ],
        "extraMetric.unit.body_water": [
            "zh-CN": "%",
            "en": "%",
            "th": "%",
            "vi": "%",
            "id": "%",
            "ms": "%",
            "fil": "%",
            "km": "%",
            "lo": "%",
            "my": "%"
        ],
        "extraMetric.unit.muscle_mass": [
            "zh-CN": "kg",
            "en": "kg",
            "th": "kg",
            "vi": "kg",
            "id": "kg",
            "ms": "kg",
            "fil": "kg",
            "km": "kg",
            "lo": "kg",
            "my": "kg"
        ],
        "extraMetric.unit.bone_mass": [
            "zh-CN": "kg",
            "en": "kg",
            "th": "kg",
            "vi": "kg",
            "id": "kg",
            "ms": "kg",
            "fil": "kg",
            "km": "kg",
            "lo": "kg",
            "my": "kg"
        ],
        "extraMetric.unit.protein": [
            "zh-CN": "kg",
            "en": "kg",
            "th": "kg",
            "vi": "kg",
            "id": "kg",
            "ms": "kg",
            "fil": "kg",
            "km": "kg",
            "lo": "kg",
            "my": "kg"
        ],
        "extraMetric.unit.respiratory_rate": [
            "zh-CN": "次/分",
            "en": "次/分",
            "th": "次/分",
            "vi": "次/分",
            "id": "次/分",
            "ms": "次/分",
            "fil": "次/分",
            "km": "次/分",
            "lo": "次/分",
            "my": "次/分"
        ],
        "extraMetric.unit.sleep_apnea": [
            "zh-CN": "次",
            "en": "次",
            "th": "次",
            "vi": "次",
            "id": "次",
            "ms": "次",
            "fil": "次",
            "km": "次",
            "lo": "次",
            "my": "次"
        ],
        "extraMetric.moreTitle": [
            "zh-CN": "更多指标",
            "en": "More metrics",
            "th": "ตัวชี้วัดเพิ่มเติม",
            "vi": "Chỉ số khác",
            "id": "Metrik lainnya",
            "ms": "Metrik lain",
            "fil": "Iba pang metrik",
            "km": "សូចនាករបន្ថែម",
            "lo": "ຕົວຊີ້ວັດເພີ່ມເຕີມ",
            "my": "ထပ်ဆောင်း ညွှန်ကိန်းများ"
        ],
        "wearable.eyebrow": [
            "zh-CN": "SMART WEARABLE",
            "en": "SMART WEARABLE",
            "th": "SMART WEARABLE",
            "vi": "SMART WEARABLE",
            "id": "SMART WEARABLE",
            "ms": "SMART WEARABLE",
            "fil": "SMART WEARABLE",
            "km": "SMART WEARABLE",
            "lo": "SMART WEARABLE",
            "my": "SMART WEARABLE"
        ],
        "wearable.title": [
            "zh-CN": "智能穿戴设备",
            "en": "Smart wearable",
            "th": "Smart wearable",
            "vi": "Smart wearable",
            "id": "Smart wearable",
            "ms": "Smart wearable",
            "fil": "Smart wearable",
            "km": "Smart wearable",
            "lo": "Smart wearable",
            "my": "Smart wearable"
        ],
        "wearable.subtitle": [
            "zh-CN": "同时支持 Veepoo 系列（IZ18/C16 等）与 CoolWear K6 手环：扫描 / 连接 / 读取并同步到健康档案。",
            "en": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile.",
            "th": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile.",
            "vi": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile.",
            "id": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile.",
            "ms": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile.",
            "fil": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile.",
            "km": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile.",
            "lo": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile.",
            "my": "Supports Veepoo series (IZ18/C16) and CoolWear K6: scan, connect, read and sync to your health profile."
        ],
        "wearable.footer": [
            "zh-CN": "Veepoo：校时后读电量/步数/睡眠/心率/血压/血氧/HRV/压力/体温；CoolWear K6：读电量/计步/心率/血氧/血压。读到的指标直接同步到健康档案。",
            "en": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile.",
            "th": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile.",
            "vi": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile.",
            "id": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile.",
            "ms": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile.",
            "fil": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile.",
            "km": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile.",
            "lo": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile.",
            "my": "Veepoo reads battery/steps/sleep/heart rate/blood pressure/SpO2/HRV/stress/temperature; CoolWear K6 reads battery/steps/heart rate/SpO2/blood pressure. Data syncs to your health profile."
        ],
        "wearable.notConnected": [
            "zh-CN": "未连接设备",
            "en": "No device connected",
            "th": "No device connected",
            "vi": "No device connected",
            "id": "No device connected",
            "ms": "No device connected",
            "fil": "No device connected",
            "km": "No device connected",
            "lo": "No device connected",
            "my": "No device connected"
        ],
        "wearable.connectDevice": [
            "zh-CN": "连接智能穿戴设备",
            "en": "Connect a wearable",
            "th": "Connect a wearable",
            "vi": "Connect a wearable",
            "id": "Connect a wearable",
            "ms": "Connect a wearable",
            "fil": "Connect a wearable",
            "km": "Connect a wearable",
            "lo": "Connect a wearable",
            "my": "Connect a wearable"
        ],
        "wearable.connectTarget": [
            "zh-CN": "连接 ",
            "en": "Connect ",
            "th": "Connect ",
            "vi": "Connect ",
            "id": "Connect ",
            "ms": "Connect ",
            "fil": "Connect ",
            "km": "Connect ",
            "lo": "Connect ",
            "my": "Connect "
        ],
        "wearable.connectDesc": [
            "zh-CN": "通过智能穿戴设备 SDK 直接扫描连接，不要在系统蓝牙里配对；密码校验（默认 0000）完成后才会读取数据。",
            "en": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000).",
            "th": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000).",
            "vi": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000).",
            "id": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000).",
            "ms": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000).",
            "fil": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000).",
            "km": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000).",
            "lo": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000).",
            "my": "Scan and connect via the wearable SDK. Do not pair in system Bluetooth. Data is read only after password verification (factory default 0000)."
        ],
        "wearable.scan": [
            "zh-CN": "扫描穿戴设备",
            "en": "Scan devices",
            "th": "Scan devices",
            "vi": "Scan devices",
            "id": "Scan devices",
            "ms": "Scan devices",
            "fil": "Scan devices",
            "km": "Scan devices",
            "lo": "Scan devices",
            "my": "Scan devices"
        ],
        "wearable.scanning": [
            "zh-CN": "扫描中…",
            "en": "Scanning…",
            "th": "Scanning…",
            "vi": "Scanning…",
            "id": "Scanning…",
            "ms": "Scanning…",
            "fil": "Scanning…",
            "km": "Scanning…",
            "lo": "Scanning…",
            "my": "Scanning…"
        ],
        "wearable.manual": [
            "zh-CN": "手动连接",
            "en": "Manual connect",
            "th": "Manual connect",
            "vi": "Manual connect",
            "id": "Manual connect",
            "ms": "Manual connect",
            "fil": "Manual connect",
            "km": "Manual connect",
            "lo": "Manual connect",
            "my": "Manual connect"
        ],
        "wearable.macHint": [
            "zh-CN": "输入设备 MAC，例如 E1:21:8C:AF:A4:5E",
            "en": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E",
            "th": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E",
            "vi": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E",
            "id": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E",
            "ms": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E",
            "fil": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E",
            "km": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E",
            "lo": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E",
            "my": "Enter device MAC, e.g. E1:21:8C:AF:A4:5E"
        ],
        "wearable.connectByMac": [
            "zh-CN": "按 MAC 连接设备",
            "en": "Connect by MAC",
            "th": "Connect by MAC",
            "vi": "Connect by MAC",
            "id": "Connect by MAC",
            "ms": "Connect by MAC",
            "fil": "Connect by MAC",
            "km": "Connect by MAC",
            "lo": "Connect by MAC",
            "my": "Connect by MAC"
        ],
        "wearable.disconnect": [
            "zh-CN": "断开连接",
            "en": "Disconnect",
            "th": "Disconnect",
            "vi": "Disconnect",
            "id": "Disconnect",
            "ms": "Disconnect",
            "fil": "Disconnect",
            "km": "Disconnect",
            "lo": "Disconnect",
            "my": "Disconnect"
        ],
        "wearable.unbind": [
            "zh-CN": "解绑智能穿戴设备（释放给其他账户）",
            "en": "Unbind wearable (release for other accounts)",
            "th": "Unbind wearable (release for other accounts)",
            "vi": "Unbind wearable (release for other accounts)",
            "id": "Unbind wearable (release for other accounts)",
            "ms": "Unbind wearable (release for other accounts)",
            "fil": "Unbind wearable (release for other accounts)",
            "km": "Unbind wearable (release for other accounts)",
            "lo": "Unbind wearable (release for other accounts)",
            "my": "Unbind wearable (release for other accounts)"
        ],
        "wearable.healthData": [
            "zh-CN": "健康数据",
            "en": "Health data",
            "th": "Health data",
            "vi": "Health data",
            "id": "Health data",
            "ms": "Health data",
            "fil": "Health data",
            "km": "Health data",
            "lo": "Health data",
            "my": "Health data"
        ],
        "wearable.readNow": [
            "zh-CN": "立即读取并同步",
            "en": "Read and sync now",
            "th": "Read and sync now",
            "vi": "Read and sync now",
            "id": "Read and sync now",
            "ms": "Read and sync now",
            "fil": "Read and sync now",
            "km": "Read and sync now",
            "lo": "Read and sync now",
            "my": "Read and sync now"
        ],
        "wearable.reading": [
            "zh-CN": "正在读取…",
            "en": "Reading…",
            "th": "Reading…",
            "vi": "Reading…",
            "id": "Reading…",
            "ms": "Reading…",
            "fil": "Reading…",
            "km": "Reading…",
            "lo": "Reading…",
            "my": "Reading…"
        ],
        "wearable.measureBp": [
            "zh-CN": "静息测一次血压",
            "en": "Measure BP once",
            "th": "Measure BP once",
            "vi": "Measure BP once",
            "id": "Measure BP once",
            "ms": "Measure BP once",
            "fil": "Measure BP once",
            "km": "Measure BP once",
            "lo": "Measure BP once",
            "my": "Measure BP once"
        ],
        "wearable.measureTemp": [
            "zh-CN": "测一次体温",
            "en": "Measure temperature",
            "th": "Measure temperature",
            "vi": "Measure temperature",
            "id": "Measure temperature",
            "ms": "Measure temperature",
            "fil": "Measure temperature",
            "km": "Measure temperature",
            "lo": "Measure temperature",
            "my": "Measure temperature"
        ],
        "wearable.capabilities": [
            "zh-CN": "设备能力 / 更多查看",
            "en": "Capabilities / more",
            "th": "Capabilities / more",
            "vi": "Capabilities / more",
            "id": "Capabilities / more",
            "ms": "Capabilities / more",
            "fil": "Capabilities / more",
            "km": "Capabilities / more",
            "lo": "Capabilities / more",
            "my": "Capabilities / more"
        ],
        "wearable.women": [
            "zh-CN": "生理期 / 排卵期",
            "en": "Menstrual / ovulation",
            "th": "Menstrual / ovulation",
            "vi": "Menstrual / ovulation",
            "id": "Menstrual / ovulation",
            "ms": "Menstrual / ovulation",
            "fil": "Menstrual / ovulation",
            "km": "Menstrual / ovulation",
            "lo": "Menstrual / ovulation",
            "my": "Menstrual / ovulation"
        ],
        "wearable.ecg": [
            "zh-CN": "测一次心电图",
            "en": "Record an ECG",
            "th": "Record an ECG",
            "vi": "Record an ECG",
            "id": "Record an ECG",
            "ms": "Record an ECG",
            "fil": "Record an ECG",
            "km": "Record an ECG",
            "lo": "Record an ECG",
            "my": "Record an ECG"
        ],
        "wearable.thisRead": [
            "zh-CN": "本次读取",
            "en": "This reading",
            "th": "This reading",
            "vi": "This reading",
            "id": "This reading",
            "ms": "This reading",
            "fil": "This reading",
            "km": "This reading",
            "lo": "This reading",
            "my": "This reading"
        ],
        "wearable.myDevices": [
            "zh-CN": "我的设备",
            "en": "My devices",
            "th": "My devices",
            "vi": "My devices",
            "id": "My devices",
            "ms": "My devices",
            "fil": "My devices",
            "km": "My devices",
            "lo": "My devices",
            "my": "My devices"
        ],
        "wearable.nearby": [
            "zh-CN": "附近设备",
            "en": "Nearby devices",
            "th": "Nearby devices",
            "vi": "Nearby devices",
            "id": "Nearby devices",
            "ms": "Nearby devices",
            "fil": "Nearby devices",
            "km": "Nearby devices",
            "lo": "Nearby devices",
            "my": "Nearby devices"
        ],
        "wearable.nearbyHint": [
            "zh-CN": "点击设备卡连接；已识别的智能穿戴设备会在扫描结束后自动置顶。",
            "en": "Tap a device card to connect. Recognized wearables are moved to the top after scanning.",
            "th": "Tap a device card to connect. Recognized wearables are moved to the top after scanning.",
            "vi": "Tap a device card to connect. Recognized wearables are moved to the top after scanning.",
            "id": "Tap a device card to connect. Recognized wearables are moved to the top after scanning.",
            "ms": "Tap a device card to connect. Recognized wearables are moved to the top after scanning.",
            "fil": "Tap a device card to connect. Recognized wearables are moved to the top after scanning.",
            "km": "Tap a device card to connect. Recognized wearables are moved to the top after scanning.",
            "lo": "Tap a device card to connect. Recognized wearables are moved to the top after scanning.",
            "my": "Tap a device card to connect. Recognized wearables are moved to the top after scanning."
        ],
        "wearable.k6.title": [
            "zh-CN": "CoolWear K6 手环",
            "en": "CoolWear K6 band",
            "th": "CoolWear K6 band",
            "vi": "CoolWear K6 band",
            "id": "CoolWear K6 band",
            "ms": "CoolWear K6 band",
            "fil": "CoolWear K6 band",
            "km": "CoolWear K6 band",
            "lo": "CoolWear K6 band",
            "my": "CoolWear K6 band"
        ],
        "wearable.k6.subtitle": [
            "zh-CN": "统一扫描/连接，不再单独进入 K6 页面",
            "en": "Unified scan/connect; no separate K6 page",
            "th": "Unified scan/connect; no separate K6 page",
            "vi": "Unified scan/connect; no separate K6 page",
            "id": "Unified scan/connect; no separate K6 page",
            "ms": "Unified scan/connect; no separate K6 page",
            "fil": "Unified scan/connect; no separate K6 page",
            "km": "Unified scan/connect; no separate K6 page",
            "lo": "Unified scan/connect; no separate K6 page",
            "my": "Unified scan/connect; no separate K6 page"
        ],
        "wearable.k6.scan": [
            "zh-CN": "扫描附近设备 ›",
            "en": "Scan nearby ›",
            "th": "Scan nearby ›",
            "vi": "Scan nearby ›",
            "id": "Scan nearby ›",
            "ms": "Scan nearby ›",
            "fil": "Scan nearby ›",
            "km": "Scan nearby ›",
            "lo": "Scan nearby ›",
            "my": "Scan nearby ›"
        ],
        "wearable.unnamed": [
            "zh-CN": "未命名设备",
            "en": "Unnamed device",
            "th": "Unnamed device",
            "vi": "Unnamed device",
            "id": "Unnamed device",
            "ms": "Unnamed device",
            "fil": "Unnamed device",
            "km": "Unnamed device",
            "lo": "Unnamed device",
            "my": "Unnamed device"
        ],
        "wearable.device": [
            "zh-CN": "穿戴设备",
            "en": "Wearable",
            "th": "Wearable",
            "vi": "Wearable",
            "id": "Wearable",
            "ms": "Wearable",
            "fil": "Wearable",
            "km": "Wearable",
            "lo": "Wearable",
            "my": "Wearable"
        ],
        "wearable.status.ready": [
            "zh-CN": "准备就绪，可扫描或按 MAC 连接",
            "en": "Ready. Scan or connect by MAC.",
            "th": "Ready. Scan or connect by MAC.",
            "vi": "Ready. Scan or connect by MAC.",
            "id": "Ready. Scan or connect by MAC.",
            "ms": "Ready. Scan or connect by MAC.",
            "fil": "Ready. Scan or connect by MAC.",
            "km": "Ready. Scan or connect by MAC.",
            "lo": "Ready. Scan or connect by MAC.",
            "my": "Ready. Scan or connect by MAC."
        ],
        "wearable.statusHint": [
            "zh-CN": "若列表中无目标设备：请先关闭厂商 App/断开其连接，或让智能穿戴设备离开充电盒重新广播。",
            "en": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises.",
            "th": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises.",
            "vi": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises.",
            "id": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises.",
            "ms": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises.",
            "fil": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises.",
            "km": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises.",
            "lo": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises.",
            "my": "If your device is missing: close the vendor app, disconnect it, or take the device out of its charging case so it re-advertises."
        ],
        "wearable.status.scanning": [
            "zh-CN": "正在扫描附近设备…",
            "en": "Scanning nearby devices…",
            "th": "Scanning nearby devices…",
            "vi": "Scanning nearby devices…",
            "id": "Scanning nearby devices…",
            "ms": "Scanning nearby devices…",
            "fil": "Scanning nearby devices…",
            "km": "Scanning nearby devices…",
            "lo": "Scanning nearby devices…",
            "my": "Scanning nearby devices…"
        ],
        "wearable.status.found": [
            "zh-CN": "发现设备",
            "en": "Devices found",
            "th": "Devices found",
            "vi": "Devices found",
            "id": "Devices found",
            "ms": "Devices found",
            "fil": "Devices found",
            "km": "Devices found",
            "lo": "Devices found",
            "my": "Devices found"
        ],
        "wearable.status.none": [
            "zh-CN": "未发现设备",
            "en": "No devices found",
            "th": "No devices found",
            "vi": "No devices found",
            "id": "No devices found",
            "ms": "No devices found",
            "fil": "No devices found",
            "km": "No devices found",
            "lo": "No devices found",
            "my": "No devices found"
        ],
        "wearable.status.scanFailed": [
            "zh-CN": "扫描失败",
            "en": "Scan failed",
            "th": "Scan failed",
            "vi": "Scan failed",
            "id": "Scan failed",
            "ms": "Scan failed",
            "fil": "Scan failed",
            "km": "Scan failed",
            "lo": "Scan failed",
            "my": "Scan failed"
        ],
        "wearable.status.connecting": [
            "zh-CN": "正在连接设备…",
            "en": "Connecting…",
            "th": "Connecting…",
            "vi": "Connecting…",
            "id": "Connecting…",
            "ms": "Connecting…",
            "fil": "Connecting…",
            "km": "Connecting…",
            "lo": "Connecting…",
            "my": "Connecting…"
        ],
        "wearable.status.noResponse": [
            "zh-CN": "设备无响应：请把设备放上充电器 10–15 秒唤醒后重试",
            "en": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry.",
            "th": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry.",
            "vi": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry.",
            "id": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry.",
            "ms": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry.",
            "fil": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry.",
            "km": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry.",
            "lo": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry.",
            "my": "No response. Put the device on its charger for 10–15 seconds to wake it, then retry."
        ],
        "wearable.status.pwdWrong": [
            "zh-CN": "设备密码不正确，请输入绑定密码",
            "en": "Incorrect device password. Please enter the binding password.",
            "th": "Incorrect device password. Please enter the binding password.",
            "vi": "Incorrect device password. Please enter the binding password.",
            "id": "Incorrect device password. Please enter the binding password.",
            "ms": "Incorrect device password. Please enter the binding password.",
            "fil": "Incorrect device password. Please enter the binding password.",
            "km": "Incorrect device password. Please enter the binding password.",
            "lo": "Incorrect device password. Please enter the binding password.",
            "my": "Incorrect device password. Please enter the binding password."
        ],
        "wearable.status.pwdOk": [
            "zh-CN": "密码验证通过，设备已连接",
            "en": "Password verified. Device connected.",
            "th": "Password verified. Device connected.",
            "vi": "Password verified. Device connected.",
            "id": "Password verified. Device connected.",
            "ms": "Password verified. Device connected.",
            "fil": "Password verified. Device connected.",
            "km": "Password verified. Device connected.",
            "lo": "Password verified. Device connected.",
            "my": "Password verified. Device connected."
        ],
        "wearable.status.cancelled": [
            "zh-CN": "已取消连接",
            "en": "Connection cancelled",
            "th": "Connection cancelled",
            "vi": "Connection cancelled",
            "id": "Connection cancelled",
            "ms": "Connection cancelled",
            "fil": "Connection cancelled",
            "km": "Connection cancelled",
            "lo": "Connection cancelled",
            "my": "Connection cancelled"
        ],
        "wearable.status.connected": [
            "zh-CN": "已连接",
            "en": "Connected",
            "th": "Connected",
            "vi": "Connected",
            "id": "Connected",
            "ms": "Connected",
            "fil": "Connected",
            "km": "Connected",
            "lo": "Connected",
            "my": "Connected"
        ],
        "wearable.status.reading": [
            "zh-CN": "正在读取智能穿戴设备数据…",
            "en": "Reading wearable data…",
            "th": "Reading wearable data…",
            "vi": "Reading wearable data…",
            "id": "Reading wearable data…",
            "ms": "Reading wearable data…",
            "fil": "Reading wearable data…",
            "km": "Reading wearable data…",
            "lo": "Reading wearable data…",
            "my": "Reading wearable data…"
        ],
        "wearable.status.synced": [
            "zh-CN": "数据已同步到健康档案",
            "en": "Synced to your health profile",
            "th": "Synced to your health profile",
            "vi": "Synced to your health profile",
            "id": "Synced to your health profile",
            "ms": "Synced to your health profile",
            "fil": "Synced to your health profile",
            "km": "Synced to your health profile",
            "lo": "Synced to your health profile",
            "my": "Synced to your health profile"
        ],
        "wearable.status.noData": [
            "zh-CN": "已连接，未读到可同步数据",
            "en": "Connected, no data to sync",
            "th": "Connected, no data to sync",
            "vi": "Connected, no data to sync",
            "id": "Connected, no data to sync",
            "ms": "Connected, no data to sync",
            "fil": "Connected, no data to sync",
            "km": "Connected, no data to sync",
            "lo": "Connected, no data to sync",
            "my": "Connected, no data to sync"
        ],
        "wearable.status.readFailed": [
            "zh-CN": "读数失败",
            "en": "Read failed",
            "th": "Read failed",
            "vi": "Read failed",
            "id": "Read failed",
            "ms": "Read failed",
            "fil": "Read failed",
            "km": "Read failed",
            "lo": "Read failed",
            "my": "Read failed"
        ],
        "wearable.status.needConnect": [
            "zh-CN": "请先连接智能穿戴设备，再读取数据",
            "en": "Connect a wearable first.",
            "th": "Connect a wearable first.",
            "vi": "Connect a wearable first.",
            "id": "Connect a wearable first.",
            "ms": "Connect a wearable first.",
            "fil": "Connect a wearable first.",
            "km": "Connect a wearable first.",
            "lo": "Connect a wearable first.",
            "my": "Connect a wearable first."
        ],
        "wearable.status.needConnectBp": [
            "zh-CN": "请先连接智能穿戴设备，再测血压",
            "en": "Connect a wearable first to measure blood pressure.",
            "th": "Connect a wearable first to measure blood pressure.",
            "vi": "Connect a wearable first to measure blood pressure.",
            "id": "Connect a wearable first to measure blood pressure.",
            "ms": "Connect a wearable first to measure blood pressure.",
            "fil": "Connect a wearable first to measure blood pressure.",
            "km": "Connect a wearable first to measure blood pressure.",
            "lo": "Connect a wearable first to measure blood pressure.",
            "my": "Connect a wearable first to measure blood pressure."
        ],
        "wearable.status.needConnectTemp": [
            "zh-CN": "请先连接智能穿戴设备，再测体温",
            "en": "Connect a wearable first to measure temperature.",
            "th": "Connect a wearable first to measure temperature.",
            "vi": "Connect a wearable first to measure temperature.",
            "id": "Connect a wearable first to measure temperature.",
            "ms": "Connect a wearable first to measure temperature.",
            "fil": "Connect a wearable first to measure temperature.",
            "km": "Connect a wearable first to measure temperature.",
            "lo": "Connect a wearable first to measure temperature.",
            "my": "Connect a wearable first to measure temperature."
        ],
        "wearable.status.syncing": [
            "zh-CN": "上一次同步尚未完成…",
            "en": "Previous sync is still running…",
            "th": "Previous sync is still running…",
            "vi": "Previous sync is still running…",
            "id": "Previous sync is still running…",
            "ms": "Previous sync is still running…",
            "fil": "Previous sync is still running…",
            "km": "Previous sync is still running…",
            "lo": "Previous sync is still running…",
            "my": "Previous sync is still running…"
        ],
        "wearable.status.measuring": [
            "zh-CN": "正在测量中，请稍候…",
            "en": "Measuring, please wait…",
            "th": "Measuring, please wait…",
            "vi": "Measuring, please wait…",
            "id": "Measuring, please wait…",
            "ms": "Measuring, please wait…",
            "fil": "Measuring, please wait…",
            "km": "Measuring, please wait…",
            "lo": "Measuring, please wait…",
            "my": "Measuring, please wait…"
        ],
        "wearable.status.disconnected": [
            "zh-CN": "已断开连接",
            "en": "Disconnected",
            "th": "Disconnected",
            "vi": "Disconnected",
            "id": "Disconnected",
            "ms": "Disconnected",
            "fil": "Disconnected",
            "km": "Disconnected",
            "lo": "Disconnected",
            "my": "Disconnected"
        ],
        "wearable.status.switching": [
            "zh-CN": "已切换设备，正在连接…",
            "en": "Switched device. Connecting…",
            "th": "Switched device. Connecting…",
            "vi": "Switched device. Connecting…",
            "id": "Switched device. Connecting…",
            "ms": "Switched device. Connecting…",
            "fil": "Switched device. Connecting…",
            "km": "Switched device. Connecting…",
            "lo": "Switched device. Connecting…",
            "my": "Switched device. Connecting…"
        ],
        "wearable.status.unbound": [
            "zh-CN": "未绑定到当前成员",
            "en": "Not bound to the current member",
            "th": "Not bound to the current member",
            "vi": "Not bound to the current member",
            "id": "Not bound to the current member",
            "ms": "Not bound to the current member",
            "fil": "Not bound to the current member",
            "km": "Not bound to the current member",
            "lo": "Not bound to the current member",
            "my": "Not bound to the current member"
        ],
        "wearable.mac.invalid": [
            "zh-CN": "MAC 格式不对，请重新输入",
            "en": "Invalid MAC format. Please retry.",
            "th": "Invalid MAC format. Please retry.",
            "vi": "Invalid MAC format. Please retry.",
            "id": "Invalid MAC format. Please retry.",
            "ms": "Invalid MAC format. Please retry.",
            "fil": "Invalid MAC format. Please retry.",
            "km": "Invalid MAC format. Please retry.",
            "lo": "Invalid MAC format. Please retry.",
            "my": "Invalid MAC format. Please retry."
        ],
        "wearable.mac.invalidDetail": [
            "zh-CN": "MAC 应为 12 位十六进制，例如 41:42:1D:C0:9C:BA",
            "en": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA",
            "th": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA",
            "vi": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA",
            "id": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA",
            "ms": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA",
            "fil": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA",
            "km": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA",
            "lo": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA",
            "my": "MAC must be 12 hex digits, e.g. 41:42:1D:C0:9C:BA"
        ],
        "wearable.pwd.title": [
            "zh-CN": "输入设备绑定密码",
            "en": "Enter device binding password",
            "th": "Enter device binding password",
            "vi": "Enter device binding password",
            "id": "Enter device binding password",
            "ms": "Enter device binding password",
            "fil": "Enter device binding password",
            "km": "Enter device binding password",
            "lo": "Enter device binding password",
            "my": "Enter device binding password"
        ],
        "wearable.pwd.placeholder": [
            "zh-CN": "4 位数字密码",
            "en": "4-digit password",
            "th": "4-digit password",
            "vi": "4-digit password",
            "id": "4-digit password",
            "ms": "4-digit password",
            "fil": "4-digit password",
            "km": "4-digit password",
            "lo": "4-digit password",
            "my": "4-digit password"
        ],
        "wearable.pwd.message": [
            "zh-CN": "这台设备已有密码，请输入当初设置的 4 位数字密码。若忘记了，可在设备菜单里恢复出厂后再连接（密码会变回 0000）。",
            "en": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000).",
            "th": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000).",
            "vi": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000).",
            "id": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000).",
            "ms": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000).",
            "fil": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000).",
            "km": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000).",
            "lo": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000).",
            "my": "This device already has a password. Enter the 4-digit password you set. If you forgot it, factory-reset the device from its menu (password returns to 0000)."
        ],
        "wearable.pwd.need4": [
            "zh-CN": "请输入 4 位数字密码",
            "en": "Enter a 4-digit password",
            "th": "Enter a 4-digit password",
            "vi": "Enter a 4-digit password",
            "id": "Enter a 4-digit password",
            "ms": "Enter a 4-digit password",
            "fil": "Enter a 4-digit password",
            "km": "Enter a 4-digit password",
            "lo": "Enter a 4-digit password",
            "my": "Enter a 4-digit password"
        ],
        "wearable.pwd.wrong": [
            "zh-CN": "密码不正确，请重新输入",
            "en": "Incorrect password. Please retry.",
            "th": "Incorrect password. Please retry.",
            "vi": "Incorrect password. Please retry.",
            "id": "Incorrect password. Please retry.",
            "ms": "Incorrect password. Please retry.",
            "fil": "Incorrect password. Please retry.",
            "km": "Incorrect password. Please retry.",
            "lo": "Incorrect password. Please retry.",
            "my": "Incorrect password. Please retry."
        ],
        "wearable.measure.bpRunning": [
            "zh-CN": "正在测量血压，请保持静息…",
            "en": "Measuring blood pressure. Please stay still…",
            "th": "Measuring blood pressure. Please stay still…",
            "vi": "Measuring blood pressure. Please stay still…",
            "id": "Measuring blood pressure. Please stay still…",
            "ms": "Measuring blood pressure. Please stay still…",
            "fil": "Measuring blood pressure. Please stay still…",
            "km": "Measuring blood pressure. Please stay still…",
            "lo": "Measuring blood pressure. Please stay still…",
            "my": "Measuring blood pressure. Please stay still…"
        ],
        "wearable.measure.bpResult": [
            "zh-CN": "血压（设备实测）",
            "en": "Blood pressure (measured)",
            "th": "Blood pressure (measured)",
            "vi": "Blood pressure (measured)",
            "id": "Blood pressure (measured)",
            "ms": "Blood pressure (measured)",
            "fil": "Blood pressure (measured)",
            "km": "Blood pressure (measured)",
            "lo": "Blood pressure (measured)",
            "my": "Blood pressure (measured)"
        ],
        "wearable.measure.bpTitle": [
            "zh-CN": "血压分析",
            "en": "Blood pressure analysis",
            "th": "Blood pressure analysis",
            "vi": "Blood pressure analysis",
            "id": "Blood pressure analysis",
            "ms": "Blood pressure analysis",
            "fil": "Blood pressure analysis",
            "km": "Blood pressure analysis",
            "lo": "Blood pressure analysis",
            "my": "Blood pressure analysis"
        ],
        "wearable.measure.bpFailed": [
            "zh-CN": "未取得血压读数，请戴好设备后重试",
            "en": "No blood pressure reading. Wear the device properly and retry.",
            "th": "No blood pressure reading. Wear the device properly and retry.",
            "vi": "No blood pressure reading. Wear the device properly and retry.",
            "id": "No blood pressure reading. Wear the device properly and retry.",
            "ms": "No blood pressure reading. Wear the device properly and retry.",
            "fil": "No blood pressure reading. Wear the device properly and retry.",
            "km": "No blood pressure reading. Wear the device properly and retry.",
            "lo": "No blood pressure reading. Wear the device properly and retry.",
            "my": "No blood pressure reading. Wear the device properly and retry."
        ],
        "wearable.measure.bpError": [
            "zh-CN": "开始血压测量失败",
            "en": "Failed to start blood pressure measurement",
            "th": "Failed to start blood pressure measurement",
            "vi": "Failed to start blood pressure measurement",
            "id": "Failed to start blood pressure measurement",
            "ms": "Failed to start blood pressure measurement",
            "fil": "Failed to start blood pressure measurement",
            "km": "Failed to start blood pressure measurement",
            "lo": "Failed to start blood pressure measurement",
            "my": "Failed to start blood pressure measurement"
        ],
        "wearable.measure.tempRunning": [
            "zh-CN": "正在测量体温（约需 30–60 秒）…",
            "en": "Measuring temperature (about 30–60s)…",
            "th": "Measuring temperature (about 30–60s)…",
            "vi": "Measuring temperature (about 30–60s)…",
            "id": "Measuring temperature (about 30–60s)…",
            "ms": "Measuring temperature (about 30–60s)…",
            "fil": "Measuring temperature (about 30–60s)…",
            "km": "Measuring temperature (about 30–60s)…",
            "lo": "Measuring temperature (about 30–60s)…",
            "my": "Measuring temperature (about 30–60s)…"
        ],
        "wearable.measure.tempResult": [
            "zh-CN": "体温（设备实测）",
            "en": "Temperature (measured)",
            "th": "Temperature (measured)",
            "vi": "Temperature (measured)",
            "id": "Temperature (measured)",
            "ms": "Temperature (measured)",
            "fil": "Temperature (measured)",
            "km": "Temperature (measured)",
            "lo": "Temperature (measured)",
            "my": "Temperature (measured)"
        ],
        "wearable.measure.tempTitle": [
            "zh-CN": "体温分析",
            "en": "Temperature analysis",
            "th": "Temperature analysis",
            "vi": "Temperature analysis",
            "id": "Temperature analysis",
            "ms": "Temperature analysis",
            "fil": "Temperature analysis",
            "km": "Temperature analysis",
            "lo": "Temperature analysis",
            "my": "Temperature analysis"
        ],
        "wearable.measure.tempFailed": [
            "zh-CN": "未取得体温读数，请重试",
            "en": "No temperature reading. Please retry.",
            "th": "No temperature reading. Please retry.",
            "vi": "No temperature reading. Please retry.",
            "id": "No temperature reading. Please retry.",
            "ms": "No temperature reading. Please retry.",
            "fil": "No temperature reading. Please retry.",
            "km": "No temperature reading. Please retry.",
            "lo": "No temperature reading. Please retry.",
            "my": "No temperature reading. Please retry."
        ],
        "wearable.measure.tempError": [
            "zh-CN": "开始体温测量失败",
            "en": "Failed to start temperature measurement",
            "th": "Failed to start temperature measurement",
            "vi": "Failed to start temperature measurement",
            "id": "Failed to start temperature measurement",
            "ms": "Failed to start temperature measurement",
            "fil": "Failed to start temperature measurement",
            "km": "Failed to start temperature measurement",
            "lo": "Failed to start temperature measurement",
            "my": "Failed to start temperature measurement"
        ],
        "wearable.bp.grade": [
            "zh-CN": "分级",
            "en": "Grade",
            "th": "Grade",
            "vi": "Grade",
            "id": "Grade",
            "ms": "Grade",
            "fil": "Grade",
            "km": "Grade",
            "lo": "Grade",
            "my": "Grade"
        ],
        "wearable.bp.grade3": [
            "zh-CN": "3 级（重度）",
            "en": "Grade 3 (severe)",
            "th": "Grade 3 (severe)",
            "vi": "Grade 3 (severe)",
            "id": "Grade 3 (severe)",
            "ms": "Grade 3 (severe)",
            "fil": "Grade 3 (severe)",
            "km": "Grade 3 (severe)",
            "lo": "Grade 3 (severe)",
            "my": "Grade 3 (severe)"
        ],
        "wearable.bp.grade2": [
            "zh-CN": "2 级（中度）",
            "en": "Grade 2 (moderate)",
            "th": "Grade 2 (moderate)",
            "vi": "Grade 2 (moderate)",
            "id": "Grade 2 (moderate)",
            "ms": "Grade 2 (moderate)",
            "fil": "Grade 2 (moderate)",
            "km": "Grade 2 (moderate)",
            "lo": "Grade 2 (moderate)",
            "my": "Grade 2 (moderate)"
        ],
        "wearable.bp.grade1": [
            "zh-CN": "1 级（轻度）",
            "en": "Grade 1 (mild)",
            "th": "Grade 1 (mild)",
            "vi": "Grade 1 (mild)",
            "id": "Grade 1 (mild)",
            "ms": "Grade 1 (mild)",
            "fil": "Grade 1 (mild)",
            "km": "Grade 1 (mild)",
            "lo": "Grade 1 (mild)",
            "my": "Grade 1 (mild)"
        ],
        "wearable.bp.highNormal": [
            "zh-CN": "正常高值",
            "en": "High-normal",
            "th": "High-normal",
            "vi": "High-normal",
            "id": "High-normal",
            "ms": "High-normal",
            "fil": "High-normal",
            "km": "High-normal",
            "lo": "High-normal",
            "my": "High-normal"
        ],
        "wearable.bp.normal": [
            "zh-CN": "正常",
            "en": "Normal",
            "th": "Normal",
            "vi": "Normal",
            "id": "Normal",
            "ms": "Normal",
            "fil": "Normal",
            "km": "Normal",
            "lo": "Normal",
            "my": "Normal"
        ],
        "wearable.bp.advice3": [
            "zh-CN": "建议尽快就医复查；如伴头痛、胸痛、视物模糊请立即就医。",
            "en": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision.",
            "th": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision.",
            "vi": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision.",
            "id": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision.",
            "ms": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision.",
            "fil": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision.",
            "km": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision.",
            "lo": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision.",
            "my": "See a doctor soon. Seek emergency care if you have headache, chest pain or blurred vision."
        ],
        "wearable.bp.advice2": [
            "zh-CN": "建议近几天连续晨起/睡前复测，并携带记录尽快复诊。",
            "en": "Re-measure morning and evening for a few days and bring the record to a doctor soon.",
            "th": "Re-measure morning and evening for a few days and bring the record to a doctor soon.",
            "vi": "Re-measure morning and evening for a few days and bring the record to a doctor soon.",
            "id": "Re-measure morning and evening for a few days and bring the record to a doctor soon.",
            "ms": "Re-measure morning and evening for a few days and bring the record to a doctor soon.",
            "fil": "Re-measure morning and evening for a few days and bring the record to a doctor soon.",
            "km": "Re-measure morning and evening for a few days and bring the record to a doctor soon.",
            "lo": "Re-measure morning and evening for a few days and bring the record to a doctor soon.",
            "my": "Re-measure morning and evening for a few days and bring the record to a doctor soon."
        ],
        "wearable.bp.advice1": [
            "zh-CN": "建议安静休息 5 分钟后复测；连续多日偏高请就医评估。",
            "en": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor.",
            "th": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor.",
            "vi": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor.",
            "id": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor.",
            "ms": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor.",
            "fil": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor.",
            "km": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor.",
            "lo": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor.",
            "my": "Rest quietly for 5 minutes and re-measure. If elevated for several days, see a doctor."
        ],
        "wearable.bp.adviceHighNormal": [
            "zh-CN": "注意低盐饮食、规律运动，保持每日固定时间测量并记录趋势。",
            "en": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend.",
            "th": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend.",
            "vi": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend.",
            "id": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend.",
            "ms": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend.",
            "fil": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend.",
            "km": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend.",
            "lo": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend.",
            "my": "Keep salt low, exercise regularly, and measure at a fixed time each day to track the trend."
        ],
        "wearable.bp.adviceNormal": [
            "zh-CN": "继续保持良好作息；如出现头晕、乏力等不适请复测。",
            "en": "Keep up good routines. Re-measure if you feel dizzy or weak.",
            "th": "Keep up good routines. Re-measure if you feel dizzy or weak.",
            "vi": "Keep up good routines. Re-measure if you feel dizzy or weak.",
            "id": "Keep up good routines. Re-measure if you feel dizzy or weak.",
            "ms": "Keep up good routines. Re-measure if you feel dizzy or weak.",
            "fil": "Keep up good routines. Re-measure if you feel dizzy or weak.",
            "km": "Keep up good routines. Re-measure if you feel dizzy or weak.",
            "lo": "Keep up good routines. Re-measure if you feel dizzy or weak.",
            "my": "Keep up good routines. Re-measure if you feel dizzy or weak."
        ],
        "wearable.bp.pulse": [
            "zh-CN": "脉压差",
            "en": "Pulse pressure",
            "th": "Pulse pressure",
            "vi": "Pulse pressure",
            "id": "Pulse pressure",
            "ms": "Pulse pressure",
            "fil": "Pulse pressure",
            "km": "Pulse pressure",
            "lo": "Pulse pressure",
            "my": "Pulse pressure"
        ],
        "wearable.bp.pulseNormal": [
            "zh-CN": "（正常范围）",
            "en": " (normal)",
            "th": " (normal)",
            "vi": " (normal)",
            "id": " (normal)",
            "ms": " (normal)",
            "fil": " (normal)",
            "km": " (normal)",
            "lo": " (normal)",
            "my": " (normal)"
        ],
        "wearable.bp.pulseAbnormal": [
            "zh-CN": "（偏高/偏低，建议关注）",
            "en": " (high/low, worth watching)",
            "th": " (high/low, worth watching)",
            "vi": " (high/low, worth watching)",
            "id": " (high/low, worth watching)",
            "ms": " (high/low, worth watching)",
            "fil": " (high/low, worth watching)",
            "km": " (high/low, worth watching)",
            "lo": " (high/low, worth watching)",
            "my": " (high/low, worth watching)"
        ],
        "wearable.bp.disclaimer": [
            "zh-CN": "说明：智能穿戴设备血压为光电估算，单次结果仅供参考，确诊/调药请以医院血压计与医生意见为准。",
            "en": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor.",
            "th": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor.",
            "vi": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor.",
            "id": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor.",
            "ms": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor.",
            "fil": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor.",
            "km": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor.",
            "lo": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor.",
            "my": "Note: wearable blood pressure is an optical estimate. A single reading is for reference only; diagnosis and medication changes must follow a clinical cuff and your doctor."
        ],
        "wearable.temp.grade": [
            "zh-CN": "分级",
            "en": "Grade",
            "th": "Grade",
            "vi": "Grade",
            "id": "Grade",
            "ms": "Grade",
            "fil": "Grade",
            "km": "Grade",
            "lo": "Grade",
            "my": "Grade"
        ],
        "wearable.temp.low": [
            "zh-CN": "偏低",
            "en": "Low",
            "th": "Low",
            "vi": "Low",
            "id": "Low",
            "ms": "Low",
            "fil": "Low",
            "km": "Low",
            "lo": "Low",
            "my": "Low"
        ],
        "wearable.temp.normal": [
            "zh-CN": "正常",
            "en": "Normal",
            "th": "Normal",
            "vi": "Normal",
            "id": "Normal",
            "ms": "Normal",
            "fil": "Normal",
            "km": "Normal",
            "lo": "Normal",
            "my": "Normal"
        ],
        "wearable.temp.lowFever": [
            "zh-CN": "低热",
            "en": "Low fever",
            "th": "Low fever",
            "vi": "Low fever",
            "id": "Low fever",
            "ms": "Low fever",
            "fil": "Low fever",
            "km": "Low fever",
            "lo": "Low fever",
            "my": "Low fever"
        ],
        "wearable.temp.midFever": [
            "zh-CN": "中度发热",
            "en": "Moderate fever",
            "th": "Moderate fever",
            "vi": "Moderate fever",
            "id": "Moderate fever",
            "ms": "Moderate fever",
            "fil": "Moderate fever",
            "km": "Moderate fever",
            "lo": "Moderate fever",
            "my": "Moderate fever"
        ],
        "wearable.temp.highFever": [
            "zh-CN": "高热",
            "en": "High fever",
            "th": "High fever",
            "vi": "High fever",
            "id": "High fever",
            "ms": "High fever",
            "fil": "High fever",
            "km": "High fever",
            "lo": "High fever",
            "my": "High fever"
        ],
        "wearable.temp.adviceLow": [
            "zh-CN": "注意保暖、补充温热饮食；若持续偏低并伴乏力畏寒，建议就医。",
            "en": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor.",
            "th": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor.",
            "vi": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor.",
            "id": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor.",
            "ms": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor.",
            "fil": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor.",
            "km": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor.",
            "lo": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor.",
            "my": "Keep warm and take warm fluids. If it stays low with fatigue or chills, see a doctor."
        ],
        "wearable.temp.adviceNormal": [
            "zh-CN": "体温正常，继续保持规律作息与充足饮水。",
            "en": "Normal temperature. Keep regular routines and stay hydrated.",
            "th": "Normal temperature. Keep regular routines and stay hydrated.",
            "vi": "Normal temperature. Keep regular routines and stay hydrated.",
            "id": "Normal temperature. Keep regular routines and stay hydrated.",
            "ms": "Normal temperature. Keep regular routines and stay hydrated.",
            "fil": "Normal temperature. Keep regular routines and stay hydrated.",
            "km": "Normal temperature. Keep regular routines and stay hydrated.",
            "lo": "Normal temperature. Keep regular routines and stay hydrated.",
            "my": "Normal temperature. Keep regular routines and stay hydrated."
        ],
        "wearable.temp.adviceLowFever": [
            "zh-CN": "多喝温水、注意休息并每 2–4 小时复测；若持续或加重请就医。",
            "en": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens.",
            "th": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens.",
            "vi": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens.",
            "id": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens.",
            "ms": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens.",
            "fil": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens.",
            "km": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens.",
            "lo": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens.",
            "my": "Drink warm water, rest, and re-measure every 2–4 hours. See a doctor if it persists or worsens."
        ],
        "wearable.temp.adviceMidFever": [
            "zh-CN": "建议休息、补水并尽快就医评估，避免自行用药掩盖病情。",
            "en": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause.",
            "th": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause.",
            "vi": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause.",
            "id": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause.",
            "ms": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause.",
            "fil": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause.",
            "km": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause.",
            "lo": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause.",
            "my": "Rest, hydrate, and see a doctor soon. Avoid self-medicating, which can mask the cause."
        ],
        "wearable.temp.adviceHighFever": [
            "zh-CN": "建议立即就医；如伴意识改变、抽搐、呼吸困难请呼叫急救。",
            "en": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty.",
            "th": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty.",
            "vi": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty.",
            "id": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty.",
            "ms": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty.",
            "fil": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty.",
            "km": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty.",
            "lo": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty.",
            "my": "Seek medical care immediately. Call emergency services if there is confusion, seizure or breathing difficulty."
        ],
        "wearable.temp.disclaimer": [
            "zh-CN": "说明：智能穿戴设备体温为体表光电估算，会受环境与佩戴影响；发热判断请以腋温/耳温计为准。",
            "en": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever.",
            "th": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever.",
            "vi": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever.",
            "id": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever.",
            "ms": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever.",
            "fil": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever.",
            "km": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever.",
            "lo": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever.",
            "my": "Note: wearable temperature is a skin-surface optical estimate affected by environment and fit. Use an axillary or ear thermometer to judge fever."
        ],
        "wearable.sync.never": [
            "zh-CN": "尚未读取数据",
            "en": "No data read yet",
            "th": "No data read yet",
            "vi": "No data read yet",
            "id": "No data read yet",
            "ms": "No data read yet",
            "fil": "No data read yet",
            "km": "No data read yet",
            "lo": "No data read yet",
            "my": "No data read yet"
        ],
        "wearable.sync.last": [
            "zh-CN": "上次同步",
            "en": "Last sync",
            "th": "Last sync",
            "vi": "Last sync",
            "id": "Last sync",
            "ms": "Last sync",
            "fil": "Last sync",
            "km": "Last sync",
            "lo": "Last sync",
            "my": "Last sync"
        ],
        "wearable.unbind.title": [
            "zh-CN": "解绑智能穿戴设备",
            "en": "Unbind wearable",
            "th": "Unbind wearable",
            "vi": "Unbind wearable",
            "id": "Unbind wearable",
            "ms": "Unbind wearable",
            "fil": "Unbind wearable",
            "km": "Unbind wearable",
            "lo": "Unbind wearable",
            "my": "Unbind wearable"
        ],
        "wearable.unbind.only": [
            "zh-CN": "仅解绑",
            "en": "Unbind only",
            "th": "Unbind only",
            "vi": "Unbind only",
            "id": "Unbind only",
            "ms": "Unbind only",
            "fil": "Unbind only",
            "km": "Unbind only",
            "lo": "Unbind only",
            "my": "Unbind only"
        ],
        "wearable.unbind.clear": [
            "zh-CN": "解绑并清除",
            "en": "Unbind and clear",
            "th": "Unbind and clear",
            "vi": "Unbind and clear",
            "id": "Unbind and clear",
            "ms": "Unbind and clear",
            "fil": "Unbind and clear",
            "km": "Unbind and clear",
            "lo": "Unbind and clear",
            "my": "Unbind and clear"
        ],
        "wearable.unbind.message": [
            "zh-CN": "解绑后本机将清除该设备的绑定信息，其他账户才能绑定使用。

「解绑并清除历史数据」会同时清空设备里保存的健康历史（恢复出厂），设备会自动关机；清除的是设备里的数据，不是 App 记录。",
            "en": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records.",
            "th": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records.",
            "vi": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records.",
            "id": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records.",
            "ms": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records.",
            "fil": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records.",
            "km": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records.",
            "lo": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records.",
            "my": "After unbinding, this phone clears the device binding so other accounts can bind it.

\"Unbind and clear\" also wipes the health history stored on the device (factory reset) and the device powers off. It clears device data, not app records."
        ],
        "wearable.unbind.none": [
            "zh-CN": "当前没有已记录的智能穿戴设备，无需解绑",
            "en": "No wearable recorded; nothing to unbind.",
            "th": "No wearable recorded; nothing to unbind.",
            "vi": "No wearable recorded; nothing to unbind.",
            "id": "No wearable recorded; nothing to unbind.",
            "ms": "No wearable recorded; nothing to unbind.",
            "fil": "No wearable recorded; nothing to unbind.",
            "km": "No wearable recorded; nothing to unbind.",
            "lo": "No wearable recorded; nothing to unbind.",
            "my": "No wearable recorded; nothing to unbind."
        ],
        "wearable.unbind.failed": [
            "zh-CN": "解绑失败",
            "en": "Unbind failed",
            "th": "Unbind failed",
            "vi": "Unbind failed",
            "id": "Unbind failed",
            "ms": "Unbind failed",
            "fil": "Unbind failed",
            "km": "Unbind failed",
            "lo": "Unbind failed",
            "my": "Unbind failed"
        ],
        "wearable.unbind.cleared": [
            "zh-CN": "已解绑，设备数据已清除，设备已关机",
            "en": "Unbound. Device data cleared and the device powered off.",
            "th": "Unbound. Device data cleared and the device powered off.",
            "vi": "Unbound. Device data cleared and the device powered off.",
            "id": "Unbound. Device data cleared and the device powered off.",
            "ms": "Unbound. Device data cleared and the device powered off.",
            "fil": "Unbound. Device data cleared and the device powered off.",
            "km": "Unbound. Device data cleared and the device powered off.",
            "lo": "Unbound. Device data cleared and the device powered off.",
            "my": "Unbound. Device data cleared and the device powered off."
        ],
        "wearable.unbind.noResponse": [
            "zh-CN": "已解绑；清除指令已下发（系统无法确认结果）",
            "en": "Unbound. Clear command sent, but the result could not be confirmed.",
            "th": "Unbound. Clear command sent, but the result could not be confirmed.",
            "vi": "Unbound. Clear command sent, but the result could not be confirmed.",
            "id": "Unbound. Clear command sent, but the result could not be confirmed.",
            "ms": "Unbound. Clear command sent, but the result could not be confirmed.",
            "fil": "Unbound. Clear command sent, but the result could not be confirmed.",
            "km": "Unbound. Clear command sent, but the result could not be confirmed.",
            "lo": "Unbound. Clear command sent, but the result could not be confirmed.",
            "my": "Unbound. Clear command sent, but the result could not be confirmed."
        ],
        "wearable.unbind.writeFailed": [
            "zh-CN": "已解绑；设备数据未能清除，请重试或在设备菜单恢复出厂",
            "en": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu.",
            "th": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu.",
            "vi": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu.",
            "id": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu.",
            "ms": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu.",
            "fil": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu.",
            "km": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu.",
            "lo": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu.",
            "my": "Unbound, but device data was not cleared. Retry or factory-reset from the device menu."
        ],
        "wearable.unbind.unsupported": [
            "zh-CN": "这个型号无法从 App 清除设备数据，已为你解绑；可在设备菜单里恢复出厂",
            "en": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu.",
            "th": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu.",
            "vi": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu.",
            "id": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu.",
            "ms": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu.",
            "fil": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu.",
            "km": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu.",
            "lo": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu.",
            "my": "This model cannot be cleared from the app. You are unbound; factory-reset from the device menu."
        ],
        "wearable.unbind.done": [
            "zh-CN": "智能穿戴设备已解绑，其他账户现在可以绑定使用",
            "en": "Wearable unbound. Other accounts can now bind it.",
            "th": "Wearable unbound. Other accounts can now bind it.",
            "vi": "Wearable unbound. Other accounts can now bind it.",
            "id": "Wearable unbound. Other accounts can now bind it.",
            "ms": "Wearable unbound. Other accounts can now bind it.",
            "fil": "Wearable unbound. Other accounts can now bind it.",
            "km": "Wearable unbound. Other accounts can now bind it.",
            "lo": "Wearable unbound. Other accounts can now bind it.",
            "my": "Wearable unbound. Other accounts can now bind it."
        ],
        "wearable.clear.title": [
            "zh-CN": "确认清除设备数据？",
            "en": "Clear device data?",
            "th": "Clear device data?",
            "vi": "Clear device data?",
            "id": "Clear device data?",
            "ms": "Clear device data?",
            "fil": "Clear device data?",
            "km": "Clear device data?",
            "lo": "Clear device data?",
            "my": "Clear device data?"
        ],
        "wearable.clear.confirm": [
            "zh-CN": "确认清除",
            "en": "Confirm clear",
            "th": "Confirm clear",
            "vi": "Confirm clear",
            "id": "Confirm clear",
            "ms": "Confirm clear",
            "fil": "Confirm clear",
            "km": "Confirm clear",
            "lo": "Confirm clear",
            "my": "Confirm clear"
        ],
        "wearable.clear.message": [
            "zh-CN": "将清空设备里保存的健康历史并恢复出厂，设备会自动关机并断开。

此操作不可撤销；App 里的历史记录会保留。",
            "en": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept.",
            "th": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept.",
            "vi": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept.",
            "id": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept.",
            "ms": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept.",
            "fil": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept.",
            "km": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept.",
            "lo": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept.",
            "my": "This wipes the health history on the device and factory-resets it; the device powers off and disconnects.

This cannot be undone. Records in the app are kept."
        ],
        "wearable.clear.sending": [
            "zh-CN": "正在向设备下发清除指令，请保持设备靠近…",
            "en": "Sending the clear command. Keep the device nearby…",
            "th": "Sending the clear command. Keep the device nearby…",
            "vi": "Sending the clear command. Keep the device nearby…",
            "id": "Sending the clear command. Keep the device nearby…",
            "ms": "Sending the clear command. Keep the device nearby…",
            "fil": "Sending the clear command. Keep the device nearby…",
            "km": "Sending the clear command. Keep the device nearby…",
            "lo": "Sending the clear command. Keep the device nearby…",
            "my": "Sending the clear command. Keep the device nearby…"
        ],
        "wearable.clear.notBound": [
            "zh-CN": "这台设备还没有完成云端绑定，无法记录清除动作；请先在设备页完成绑定",
            "en": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first.",
            "th": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first.",
            "vi": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first.",
            "id": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first.",
            "ms": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first.",
            "fil": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first.",
            "km": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first.",
            "lo": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first.",
            "my": "This device is not bound to the cloud yet, so the clear action cannot be recorded. Bind it first."
        ],
        "wearable.clear.unsupported": [
            "zh-CN": "该型号不支持从 App 清除，已完成解绑",
            "en": "This model cannot be cleared from the app; unbind done.",
            "th": "This model cannot be cleared from the app; unbind done.",
            "vi": "This model cannot be cleared from the app; unbind done.",
            "id": "This model cannot be cleared from the app; unbind done.",
            "ms": "This model cannot be cleared from the app; unbind done.",
            "fil": "This model cannot be cleared from the app; unbind done.",
            "km": "This model cannot be cleared from the app; unbind done.",
            "lo": "This model cannot be cleared from the app; unbind done.",
            "my": "This model cannot be cleared from the app; unbind done."
        ],
        "wearable.clear.prepareFailed": [
            "zh-CN": "无法发起清除",
            "en": "Could not start the clear",
            "th": "Could not start the clear",
            "vi": "Could not start the clear",
            "id": "Could not start the clear",
            "ms": "Could not start the clear",
            "fil": "Could not start the clear",
            "km": "Could not start the clear",
            "lo": "Could not start the clear",
            "my": "Could not start the clear"
        ],
        "wearable.conflict.title": [
            "zh-CN": "已绑定其他智能设备",
            "en": "Another wearable is bound",
            "th": "Another wearable is bound",
            "vi": "Another wearable is bound",
            "id": "Another wearable is bound",
            "ms": "Another wearable is bound",
            "fil": "Another wearable is bound",
            "km": "Another wearable is bound",
            "lo": "Another wearable is bound",
            "my": "Another wearable is bound"
        ],
        "wearable.conflict.unbindOld": [
            "zh-CN": "解绑旧设备",
            "en": "Unbind old device",
            "th": "Unbind old device",
            "vi": "Unbind old device",
            "id": "Unbind old device",
            "ms": "Unbind old device",
            "fil": "Unbind old device",
            "km": "Unbind old device",
            "lo": "Unbind old device",
            "my": "Unbind old device"
        ],
        "wearable.alreadyActive": [
            "zh-CN": "当前已是该设备",
            "en": "This is already the active device",
            "th": "This is already the active device",
            "vi": "This is already the active device",
            "id": "This is already the active device",
            "ms": "This is already the active device",
            "fil": "This is already the active device",
            "km": "This is already the active device",
            "lo": "This is already the active device",
            "my": "This is already the active device"
        ],
        "wearable.cap.base": [
            "zh-CN": "读取电量、步数、睡眠、心率、血氧",
            "en": "Reads battery, steps, sleep, heart rate, SpO2",
            "th": "Reads battery, steps, sleep, heart rate, SpO2",
            "vi": "Reads battery, steps, sleep, heart rate, SpO2",
            "id": "Reads battery, steps, sleep, heart rate, SpO2",
            "ms": "Reads battery, steps, sleep, heart rate, SpO2",
            "fil": "Reads battery, steps, sleep, heart rate, SpO2",
            "km": "Reads battery, steps, sleep, heart rate, SpO2",
            "lo": "Reads battery, steps, sleep, heart rate, SpO2",
            "my": "Reads battery, steps, sleep, heart rate, SpO2"
        ],
        "wearable.cap.bp": [
            "zh-CN": "血压",
            "en": "blood pressure",
            "th": "blood pressure",
            "vi": "blood pressure",
            "id": "blood pressure",
            "ms": "blood pressure",
            "fil": "blood pressure",
            "km": "blood pressure",
            "lo": "blood pressure",
            "my": "blood pressure"
        ],
        "wearable.cap.hrv": [
            "zh-CN": "HRV",
            "en": "HRV",
            "th": "HRV",
            "vi": "HRV",
            "id": "HRV",
            "ms": "HRV",
            "fil": "HRV",
            "km": "HRV",
            "lo": "HRV",
            "my": "HRV"
        ],
        "wearable.cap.stress": [
            "zh-CN": "压力",
            "en": "stress",
            "th": "stress",
            "vi": "stress",
            "id": "stress",
            "ms": "stress",
            "fil": "stress",
            "km": "stress",
            "lo": "stress",
            "my": "stress"
        ],
        "wearable.cap.temp": [
            "zh-CN": "体温",
            "en": "temperature",
            "th": "temperature",
            "vi": "temperature",
            "id": "temperature",
            "ms": "temperature",
            "fil": "temperature",
            "km": "temperature",
            "lo": "temperature",
            "my": "temperature"
        ],
        "wearable.cap.tail": [
            "zh-CN": "，并同步到当前成员的健康档案。",
            "en": ", and syncs to the current member's health profile.",
            "th": ", and syncs to the current member's health profile.",
            "vi": ", and syncs to the current member's health profile.",
            "id": ", and syncs to the current member's health profile.",
            "ms": ", and syncs to the current member's health profile.",
            "fil": ", and syncs to the current member's health profile.",
            "km": ", and syncs to the current member's health profile.",
            "lo": ", and syncs to the current member's health profile.",
            "my": ", and syncs to the current member's health profile."
        ],
        "wearable.metric.battery": [
            "zh-CN": "电量",
            "en": "Battery",
            "th": "Battery",
            "vi": "Battery",
            "id": "Battery",
            "ms": "Battery",
            "fil": "Battery",
            "km": "Battery",
            "lo": "Battery",
            "my": "Battery"
        ],
        "wearable.metric.steps": [
            "zh-CN": "步数",
            "en": "Steps",
            "th": "Steps",
            "vi": "Steps",
            "id": "Steps",
            "ms": "Steps",
            "fil": "Steps",
            "km": "Steps",
            "lo": "Steps",
            "my": "Steps"
        ],
        "wearable.metric.hr": [
            "zh-CN": "心率",
            "en": "Heart rate",
            "th": "Heart rate",
            "vi": "Heart rate",
            "id": "Heart rate",
            "ms": "Heart rate",
            "fil": "Heart rate",
            "km": "Heart rate",
            "lo": "Heart rate",
            "my": "Heart rate"
        ],
        "wearable.metric.bp": [
            "zh-CN": "血压",
            "en": "Blood pressure",
            "th": "Blood pressure",
            "vi": "Blood pressure",
            "id": "Blood pressure",
            "ms": "Blood pressure",
            "fil": "Blood pressure",
            "km": "Blood pressure",
            "lo": "Blood pressure",
            "my": "Blood pressure"
        ],
        "wearable.metric.spo2": [
            "zh-CN": "血氧",
            "en": "SpO2",
            "th": "SpO2",
            "vi": "SpO2",
            "id": "SpO2",
            "ms": "SpO2",
            "fil": "SpO2",
            "km": "SpO2",
            "lo": "SpO2",
            "my": "SpO2"
        ],
        "wearable.metric.sleep": [
            "zh-CN": "睡眠",
            "en": "Sleep",
            "th": "Sleep",
            "vi": "Sleep",
            "id": "Sleep",
            "ms": "Sleep",
            "fil": "Sleep",
            "km": "Sleep",
            "lo": "Sleep",
            "my": "Sleep"
        ],
        "wearable.metric.hrv": [
            "zh-CN": "HRV",
            "en": "HRV",
            "th": "HRV",
            "vi": "HRV",
            "id": "HRV",
            "ms": "HRV",
            "fil": "HRV",
            "km": "HRV",
            "lo": "HRV",
            "my": "HRV"
        ],
        "wearable.metric.stress": [
            "zh-CN": "压力",
            "en": "Stress",
            "th": "Stress",
            "vi": "Stress",
            "id": "Stress",
            "ms": "Stress",
            "fil": "Stress",
            "km": "Stress",
            "lo": "Stress",
            "my": "Stress"
        ],
        "wearable.metric.temp": [
            "zh-CN": "体温",
            "en": "Temperature",
            "th": "Temperature",
            "vi": "Temperature",
            "id": "Temperature",
            "ms": "Temperature",
            "fil": "Temperature",
            "km": "Temperature",
            "lo": "Temperature",
            "my": "Temperature"
        ],
        "wearable.action.connect": [
            "zh-CN": "连接",
            "en": "Connect",
            "th": "Connect",
            "vi": "Connect",
            "id": "Connect",
            "ms": "Connect",
            "fil": "Connect",
            "km": "Connect",
            "lo": "Connect",
            "my": "Connect"
        ],
        "voicefull.title": [
            "zh-CN": "语音问询",
            "en": "Voice consultation",
            "th": "Voice consultation",
            "vi": "Voice consultation",
            "id": "Voice consultation",
            "ms": "Voice consultation",
            "fil": "Voice consultation",
            "km": "Voice consultation",
            "lo": "Voice consultation",
            "my": "Voice consultation"
        ],
        "voicefull.chip1": [
            "zh-CN": "我有点睡不着，想做一次问询",
            "en": "I can't sleep well; I'd like a consultation",
            "th": "I can't sleep well; I'd like a consultation",
            "vi": "I can't sleep well; I'd like a consultation",
            "id": "I can't sleep well; I'd like a consultation",
            "ms": "I can't sleep well; I'd like a consultation",
            "fil": "I can't sleep well; I'd like a consultation",
            "km": "I can't sleep well; I'd like a consultation",
            "lo": "I can't sleep well; I'd like a consultation",
            "my": "I can't sleep well; I'd like a consultation"
        ],
        "voicefull.chip2": [
            "zh-CN": "今天身体怎么样",
            "en": "How is my health today?",
            "th": "How is my health today?",
            "vi": "How is my health today?",
            "id": "How is my health today?",
            "ms": "How is my health today?",
            "fil": "How is my health today?",
            "km": "How is my health today?",
            "lo": "How is my health today?",
            "my": "How is my health today?"
        ],
        "voicefull.chip3": [
            "zh-CN": "我想做一次问询",
            "en": "I'd like a consultation",
            "th": "I'd like a consultation",
            "vi": "I'd like a consultation",
            "id": "I'd like a consultation",
            "ms": "I'd like a consultation",
            "fil": "I'd like a consultation",
            "km": "I'd like a consultation",
            "lo": "I'd like a consultation",
            "my": "I'd like a consultation"
        ],
        "voicefull.textMode": [
            "zh-CN": "文字提问",
            "en": "Type instead",
            "th": "Type instead",
            "vi": "Type instead",
            "id": "Type instead",
            "ms": "Type instead",
            "fil": "Type instead",
            "km": "Type instead",
            "lo": "Type instead",
            "my": "Type instead"
        ],
        "voicefull.sos": [
            "zh-CN": "拨打 120",
            "en": "Call 120",
            "th": "Call 120",
            "vi": "Call 120",
            "id": "Call 120",
            "ms": "Call 120",
            "fil": "Call 120",
            "km": "Call 120",
            "lo": "Call 120",
            "my": "Call 120"
        ],
        "voicefull.thinking": [
            "zh-CN": "正在理解并生成回答…",
            "en": "Understanding and generating an answer…",
            "th": "Understanding and generating an answer…",
            "vi": "Understanding and generating an answer…",
            "id": "Understanding and generating an answer…",
            "ms": "Understanding and generating an answer…",
            "fil": "Understanding and generating an answer…",
            "km": "Understanding and generating an answer…",
            "lo": "Understanding and generating an answer…",
            "my": "Understanding and generating an answer…"
        ],
        "voicefull.noAnswer": [
            "zh-CN": "这次没有取到回答，请再说一次。",
            "en": "No answer this time. Please try again.",
            "th": "No answer this time. Please try again.",
            "vi": "No answer this time. Please try again.",
            "id": "No answer this time. Please try again.",
            "ms": "No answer this time. Please try again.",
            "fil": "No answer this time. Please try again.",
            "km": "No answer this time. Please try again.",
            "lo": "No answer this time. Please try again.",
            "my": "No answer this time. Please try again."
        ],
        "voicefull.answerFailed": [
            "zh-CN": "网络或服务暂时不可用，请稍后再试。",
            "en": "Network or service is temporarily unavailable. Please retry later.",
            "th": "Network or service is temporarily unavailable. Please retry later.",
            "vi": "Network or service is temporarily unavailable. Please retry later.",
            "id": "Network or service is temporarily unavailable. Please retry later.",
            "ms": "Network or service is temporarily unavailable. Please retry later.",
            "fil": "Network or service is temporarily unavailable. Please retry later.",
            "km": "Network or service is temporarily unavailable. Please retry later.",
            "lo": "Network or service is temporarily unavailable. Please retry later.",
            "my": "Network or service is temporarily unavailable. Please retry later."
        ],
        "voicefull.endReply": [
            "zh-CN": "好的，我先退下了。需要时再叫我。",
            "en": "Okay, I'll step back. Call me when you need me.",
            "th": "Okay, I'll step back. Call me when you need me.",
            "vi": "Okay, I'll step back. Call me when you need me.",
            "id": "Okay, I'll step back. Call me when you need me.",
            "ms": "Okay, I'll step back. Call me when you need me.",
            "fil": "Okay, I'll step back. Call me when you need me.",
            "km": "Okay, I'll step back. Call me when you need me.",
            "lo": "Okay, I'll step back. Call me when you need me.",
            "my": "Okay, I'll step back. Call me when you need me."
        ],
        "voicefull.status.idle": [
            "zh-CN": "轻触开始",
            "en": "Tap to start",
            "th": "Tap to start",
            "vi": "Tap to start",
            "id": "Tap to start",
            "ms": "Tap to start",
            "fil": "Tap to start",
            "km": "Tap to start",
            "lo": "Tap to start",
            "my": "Tap to start"
        ],
        "voicefull.status.listening": [
            "zh-CN": "我在听，慢慢说",
            "en": "I'm listening, take your time",
            "th": "I'm listening, take your time",
            "vi": "I'm listening, take your time",
            "id": "I'm listening, take your time",
            "ms": "I'm listening, take your time",
            "fil": "I'm listening, take your time",
            "km": "I'm listening, take your time",
            "lo": "I'm listening, take your time",
            "my": "I'm listening, take your time"
        ],
        "voicefull.status.understanding": [
            "zh-CN": "正在理解你刚才的话…",
            "en": "Understanding what you said…",
            "th": "Understanding what you said…",
            "vi": "Understanding what you said…",
            "id": "Understanding what you said…",
            "ms": "Understanding what you said…",
            "fil": "Understanding what you said…",
            "km": "Understanding what you said…",
            "lo": "Understanding what you said…",
            "my": "Understanding what you said…"
        ],
        "voicefull.status.thinking": [
            "zh-CN": "正在理解并生成回答…",
            "en": "Thinking and generating an answer…",
            "th": "Thinking and generating an answer…",
            "vi": "Thinking and generating an answer…",
            "id": "Thinking and generating an answer…",
            "ms": "Thinking and generating an answer…",
            "fil": "Thinking and generating an answer…",
            "km": "Thinking and generating an answer…",
            "lo": "Thinking and generating an answer…",
            "my": "Thinking and generating an answer…"
        ],
        "voicefull.status.done": [
            "zh-CN": "回答完成",
            "en": "Answer ready",
            "th": "Answer ready",
            "vi": "Answer ready",
            "id": "Answer ready",
            "ms": "Answer ready",
            "fil": "Answer ready",
            "km": "Answer ready",
            "lo": "Answer ready",
            "my": "Answer ready"
        ],
        "voicefull.status.ended": [
            "zh-CN": "本轮已结束",
            "en": "Session ended",
            "th": "Session ended",
            "vi": "Session ended",
            "id": "Session ended",
            "ms": "Session ended",
            "fil": "Session ended",
            "km": "Session ended",
            "lo": "Session ended",
            "my": "Session ended"
        ],
        "voicefull.status.error": [
            "zh-CN": "我没听清，请再说一次",
            "en": "I didn't catch that. Please say it again.",
            "th": "I didn't catch that. Please say it again.",
            "vi": "I didn't catch that. Please say it again.",
            "id": "I didn't catch that. Please say it again.",
            "ms": "I didn't catch that. Please say it again.",
            "fil": "I didn't catch that. Please say it again.",
            "km": "I didn't catch that. Please say it again.",
            "lo": "I didn't catch that. Please say it again.",
            "my": "I didn't catch that. Please say it again."
        ],
        "voicefull.status.failed": [
            "zh-CN": "回答失败，请稍后再试",
            "en": "Failed to answer. Please retry later.",
            "th": "Failed to answer. Please retry later.",
            "vi": "Failed to answer. Please retry later.",
            "id": "Failed to answer. Please retry later.",
            "ms": "Failed to answer. Please retry later.",
            "fil": "Failed to answer. Please retry later.",
            "km": "Failed to answer. Please retry later.",
            "lo": "Failed to answer. Please retry later.",
            "my": "Failed to answer. Please retry later."
        ],
        "voicefull.tip.idle": [
            "zh-CN": "轻触麦克风开始说话",
            "en": "Tap the microphone to speak",
            "th": "Tap the microphone to speak",
            "vi": "Tap the microphone to speak",
            "id": "Tap the microphone to speak",
            "ms": "Tap the microphone to speak",
            "fil": "Tap the microphone to speak",
            "km": "Tap the microphone to speak",
            "lo": "Tap the microphone to speak",
            "my": "Tap the microphone to speak"
        ],
        "voicefull.tip.listening": [
            "zh-CN": "再按一下结束",
            "en": "Tap again to stop",
            "th": "Tap again to stop",
            "vi": "Tap again to stop",
            "id": "Tap again to stop",
            "ms": "Tap again to stop",
            "fil": "Tap again to stop",
            "km": "Tap again to stop",
            "lo": "Tap again to stop",
            "my": "Tap again to stop"
        ],
        "voicefull.tip.error": [
            "zh-CN": "可以重试，或改用文字提问",
            "en": "Retry, or type your question instead",
            "th": "Retry, or type your question instead",
            "vi": "Retry, or type your question instead",
            "id": "Retry, or type your question instead",
            "ms": "Retry, or type your question instead",
            "fil": "Retry, or type your question instead",
            "km": "Retry, or type your question instead",
            "lo": "Retry, or type your question instead",
            "my": "Retry, or type your question instead"
        ],
        "voicefull.unavailable.title": [
            "zh-CN": "语音暂不可用",
            "en": "Voice unavailable",
            "th": "Voice unavailable",
            "vi": "Voice unavailable",
            "id": "Voice unavailable",
            "ms": "Voice unavailable",
            "fil": "Voice unavailable",
            "km": "Voice unavailable",
            "lo": "Voice unavailable",
            "my": "Voice unavailable"
        ],
        "voicefull.unavailable.message": [
            "zh-CN": "这台设备的语音识别暂不可用（可能未开启听写与麦克风权限）。可改用文字提问，功能完全一致。",
            "en": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical.",
            "th": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical.",
            "vi": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical.",
            "id": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical.",
            "ms": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical.",
            "fil": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical.",
            "km": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical.",
            "lo": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical.",
            "my": "Speech recognition is unavailable (dictation or microphone permission may be off). You can type instead; features are identical."
        ],
        "voicefull.unavailable.textMode": [
            "zh-CN": "改用文字提问",
            "en": "Type instead",
            "th": "Type instead",
            "vi": "Type instead",
            "id": "Type instead",
            "ms": "Type instead",
            "fil": "Type instead",
            "km": "Type instead",
            "lo": "Type instead",
            "my": "Type instead"
        ],
        "other.eyebrow": [
            "zh-CN": "MORE",
            "en": "MORE",
            "th": "MORE",
            "vi": "MORE",
            "id": "MORE",
            "ms": "MORE",
            "fil": "MORE",
            "km": "MORE",
            "lo": "MORE",
            "my": "MORE"
        ],
        "other.title": [
            "zh-CN": "其他",
            "en": "More",
            "th": "More",
            "vi": "More",
            "id": "More",
            "ms": "More",
            "fil": "More",
            "km": "More",
            "lo": "More",
            "my": "More"
        ],
        "other.subtitle": [
            "zh-CN": "低频入口收在这里，常用功能仍保留在「我的」首屏。",
            "en": "Less-used entries live here; frequent ones stay on the Me screen.",
            "th": "Less-used entries live here; frequent ones stay on the Me screen.",
            "vi": "Less-used entries live here; frequent ones stay on the Me screen.",
            "id": "Less-used entries live here; frequent ones stay on the Me screen.",
            "ms": "Less-used entries live here; frequent ones stay on the Me screen.",
            "fil": "Less-used entries live here; frequent ones stay on the Me screen.",
            "km": "Less-used entries live here; frequent ones stay on the Me screen.",
            "lo": "Less-used entries live here; frequent ones stay on the Me screen.",
            "my": "Less-used entries live here; frequent ones stay on the Me screen."
        ],
        "other.section.care": [
            "zh-CN": "照护与家人",
            "en": "Care and family",
            "th": "Care and family",
            "vi": "Care and family",
            "id": "Care and family",
            "ms": "Care and family",
            "fil": "Care and family",
            "km": "Care and family",
            "lo": "Care and family",
            "my": "Care and family"
        ],
        "other.section.health": [
            "zh-CN": "健康与记录",
            "en": "Health and records",
            "th": "Health and records",
            "vi": "Health and records",
            "id": "Health and records",
            "ms": "Health and records",
            "fil": "Health and records",
            "km": "Health and records",
            "lo": "Health and records",
            "my": "Health and records"
        ],
        "other.section.voice": [
            "zh-CN": "语音与辅助",
            "en": "Voice and assistance",
            "th": "Voice and assistance",
            "vi": "Voice and assistance",
            "id": "Voice and assistance",
            "ms": "Voice and assistance",
            "fil": "Voice and assistance",
            "km": "Voice and assistance",
            "lo": "Voice and assistance",
            "my": "Voice and assistance"
        ],
        "other.section.settings": [
            "zh-CN": "设置与授权",
            "en": "Settings and permissions",
            "th": "Settings and permissions",
            "vi": "Settings and permissions",
            "id": "Settings and permissions",
            "ms": "Settings and permissions",
            "fil": "Settings and permissions",
            "km": "Settings and permissions",
            "lo": "Settings and permissions",
            "my": "Settings and permissions"
        ],
        "other.shareCard.title": [
            "zh-CN": "分享健康成果卡",
            "en": "Share health card",
            "th": "Share health card",
            "vi": "Share health card",
            "id": "Share health card",
            "ms": "Share health card",
            "fil": "Share health card",
            "km": "Share health card",
            "lo": "Share health card",
            "my": "Share health card"
        ],
        "other.shareCard.desc": [
            "zh-CN": "生成每日 / 每周健康成果卡，保存或分享给家人",
            "en": "Create a daily or weekly health card to save or share",
            "th": "Create a daily or weekly health card to save or share",
            "vi": "Create a daily or weekly health card to save or share",
            "id": "Create a daily or weekly health card to save or share",
            "ms": "Create a daily or weekly health card to save or share",
            "fil": "Create a daily or weekly health card to save or share",
            "km": "Create a daily or weekly health card to save or share",
            "lo": "Create a daily or weekly health card to save or share",
            "my": "Create a daily or weekly health card to save or share"
        ],
        "other.scripts.title": [
            "zh-CN": "照护话术卡",
            "en": "Caregiver scripts",
            "th": "Caregiver scripts",
            "vi": "Caregiver scripts",
            "id": "Caregiver scripts",
            "ms": "Caregiver scripts",
            "fil": "Caregiver scripts",
            "km": "Caregiver scripts",
            "lo": "Caregiver scripts",
            "my": "Caregiver scripts"
        ],
        "other.scripts.desc": [
            "zh-CN": "不肯吃药 / 反复问 / 情绪激动 / 不肯就医，照着说",
            "en": "Scripts for refusing medication, repeated questions, agitation, refusing care",
            "th": "Scripts for refusing medication, repeated questions, agitation, refusing care",
            "vi": "Scripts for refusing medication, repeated questions, agitation, refusing care",
            "id": "Scripts for refusing medication, repeated questions, agitation, refusing care",
            "ms": "Scripts for refusing medication, repeated questions, agitation, refusing care",
            "fil": "Scripts for refusing medication, repeated questions, agitation, refusing care",
            "km": "Scripts for refusing medication, repeated questions, agitation, refusing care",
            "lo": "Scripts for refusing medication, repeated questions, agitation, refusing care",
            "my": "Scripts for refusing medication, repeated questions, agitation, refusing care"
        ],
        "other.burnout.title": [
            "zh-CN": "照护者状态",
            "en": "Caregiver burnout",
            "th": "Caregiver burnout",
            "vi": "Caregiver burnout",
            "id": "Caregiver burnout",
            "ms": "Caregiver burnout",
            "fil": "Caregiver burnout",
            "km": "Caregiver burnout",
            "lo": "Caregiver burnout",
            "my": "Caregiver burnout"
        ],
        "other.burnout.desc": [
            "zh-CN": "6 道题，看看自己累到什么程度",
            "en": "Six questions to check your own strain",
            "th": "Six questions to check your own strain",
            "vi": "Six questions to check your own strain",
            "id": "Six questions to check your own strain",
            "ms": "Six questions to check your own strain",
            "fil": "Six questions to check your own strain",
            "km": "Six questions to check your own strain",
            "lo": "Six questions to check your own strain",
            "my": "Six questions to check your own strain"
        ],
        "other.familyCare.title": [
            "zh-CN": "家人留言与节日",
            "en": "Family messages and dates",
            "th": "Family messages and dates",
            "vi": "Family messages and dates",
            "id": "Family messages and dates",
            "ms": "Family messages and dates",
            "fil": "Family messages and dates",
            "km": "Family messages and dates",
            "lo": "Family messages and dates",
            "my": "Family messages and dates"
        ],
        "other.familyCare.desc": [
            "zh-CN": "给家人留句话；提前知道生日和节日",
            "en": "Leave a message; know birthdays and holidays in advance",
            "th": "Leave a message; know birthdays and holidays in advance",
            "vi": "Leave a message; know birthdays and holidays in advance",
            "id": "Leave a message; know birthdays and holidays in advance",
            "ms": "Leave a message; know birthdays and holidays in advance",
            "fil": "Leave a message; know birthdays and holidays in advance",
            "km": "Leave a message; know birthdays and holidays in advance",
            "lo": "Leave a message; know birthdays and holidays in advance",
            "my": "Leave a message; know birthdays and holidays in advance"
        ],
        "other.emergency.title": [
            "zh-CN": "紧急求助",
            "en": "Emergency help",
            "th": "Emergency help",
            "vi": "Emergency help",
            "id": "Emergency help",
            "ms": "Emergency help",
            "fil": "Emergency help",
            "km": "Emergency help",
            "lo": "Emergency help",
            "my": "Emergency help"
        ],
        "other.emergency.desc": [
            "zh-CN": "通知家人并共享位置，或一键拨打 120",
            "en": "Notify family and share location, or call 120",
            "th": "Notify family and share location, or call 120",
            "vi": "Notify family and share location, or call 120",
            "id": "Notify family and share location, or call 120",
            "ms": "Notify family and share location, or call 120",
            "fil": "Notify family and share location, or call 120",
            "km": "Notify family and share location, or call 120",
            "lo": "Notify family and share location, or call 120",
            "my": "Notify family and share location, or call 120"
        ],
        "other.emergency.call120": [
            "zh-CN": "拨打 120",
            "en": "Call 120",
            "th": "Call 120",
            "vi": "Call 120",
            "id": "Call 120",
            "ms": "Call 120",
            "fil": "Call 120",
            "km": "Call 120",
            "lo": "Call 120",
            "my": "Call 120"
        ],
        "other.emergency.shareLocation": [
            "zh-CN": "通知家人并共享位置",
            "en": "Notify family and share location",
            "th": "Notify family and share location",
            "vi": "Notify family and share location",
            "id": "Notify family and share location",
            "ms": "Notify family and share location",
            "fil": "Notify family and share location",
            "km": "Notify family and share location",
            "lo": "Notify family and share location",
            "my": "Notify family and share location"
        ],
        "other.emergency.sharePrompt": [
            "zh-CN": "请帮我通知家人并共享我当前的位置，我可能需要紧急帮助。",
            "en": "Please notify my family and share my current location. I may need urgent help.",
            "th": "Please notify my family and share my current location. I may need urgent help.",
            "vi": "Please notify my family and share my current location. I may need urgent help.",
            "id": "Please notify my family and share my current location. I may need urgent help.",
            "ms": "Please notify my family and share my current location. I may need urgent help.",
            "fil": "Please notify my family and share my current location. I may need urgent help.",
            "km": "Please notify my family and share my current location. I may need urgent help.",
            "lo": "Please notify my family and share my current location. I may need urgent help.",
            "my": "Please notify my family and share my current location. I may need urgent help."
        ],
        "other.emergency.message": [
            "zh-CN": "紧急情况请优先直接拨打 120。这里可以同时通知家人。",
            "en": "In an emergency, call 120 first. You can also notify your family here.",
            "th": "In an emergency, call 120 first. You can also notify your family here.",
            "vi": "In an emergency, call 120 first. You can also notify your family here.",
            "id": "In an emergency, call 120 first. You can also notify your family here.",
            "ms": "In an emergency, call 120 first. You can also notify your family here.",
            "fil": "In an emergency, call 120 first. You can also notify your family here.",
            "km": "In an emergency, call 120 first. You can also notify your family here.",
            "lo": "In an emergency, call 120 first. You can also notify your family here.",
            "my": "In an emergency, call 120 first. You can also notify your family here."
        ],
        "other.privacy.title": [
            "zh-CN": "隐私与授权",
            "en": "Privacy and permissions",
            "th": "Privacy and permissions",
            "vi": "Privacy and permissions",
            "id": "Privacy and permissions",
            "ms": "Privacy and permissions",
            "fil": "Privacy and permissions",
            "km": "Privacy and permissions",
            "lo": "Privacy and permissions",
            "my": "Privacy and permissions"
        ],
        "other.privacy.desc": [
            "zh-CN": "看哪些数据在采集，随时撤回",
            "en": "See what is collected and withdraw anytime",
            "th": "See what is collected and withdraw anytime",
            "vi": "See what is collected and withdraw anytime",
            "id": "See what is collected and withdraw anytime",
            "ms": "See what is collected and withdraw anytime",
            "fil": "See what is collected and withdraw anytime",
            "km": "See what is collected and withdraw anytime",
            "lo": "See what is collected and withdraw anytime",
            "my": "See what is collected and withdraw anytime"
        ],
        "other.weekly.title": [
            "zh-CN": "本周小结",
            "en": "Weekly summary",
            "th": "Weekly summary",
            "vi": "Weekly summary",
            "id": "Weekly summary",
            "ms": "Weekly summary",
            "fil": "Weekly summary",
            "km": "Weekly summary",
            "lo": "Weekly summary",
            "my": "Weekly summary"
        ],
        "other.weekly.desc": [
            "zh-CN": "一句话结论 + 这周过得怎么样",
            "en": "One-line conclusion plus how the week went",
            "th": "One-line conclusion plus how the week went",
            "vi": "One-line conclusion plus how the week went",
            "id": "One-line conclusion plus how the week went",
            "ms": "One-line conclusion plus how the week went",
            "fil": "One-line conclusion plus how the week went",
            "km": "One-line conclusion plus how the week went",
            "lo": "One-line conclusion plus how the week went",
            "my": "One-line conclusion plus how the week went"
        ],
        "other.checkIn.title": [
            "zh-CN": "报个平安",
            "en": "Check in",
            "th": "Check in",
            "vi": "Check in",
            "id": "Check in",
            "ms": "Check in",
            "fil": "Check in",
            "km": "Check in",
            "lo": "Check in",
            "my": "Check in"
        ],
        "other.checkIn.desc": [
            "zh-CN": "起床了 / 出门了 / 回来了，一点就告诉家人",
            "en": "Woke up / went out / came back — one tap tells your family",
            "th": "Woke up / went out / came back — one tap tells your family",
            "vi": "Woke up / went out / came back — one tap tells your family",
            "id": "Woke up / went out / came back — one tap tells your family",
            "ms": "Woke up / went out / came back — one tap tells your family",
            "fil": "Woke up / went out / came back — one tap tells your family",
            "km": "Woke up / went out / came back — one tap tells your family",
            "lo": "Woke up / went out / came back — one tap tells your family",
            "my": "Woke up / went out / came back — one tap tells your family"
        ],
        "other.dialect.title": [
            "zh-CN": "语音与方言",
            "en": "Voice and dialect",
            "th": "Voice and dialect",
            "vi": "Voice and dialect",
            "id": "Voice and dialect",
            "ms": "Voice and dialect",
            "fil": "Voice and dialect",
            "km": "Voice and dialect",
            "lo": "Voice and dialect",
            "my": "Voice and dialect"
        ],
        "other.dialect.desc": [
            "zh-CN": "普通话 / 粤语 / 四川话",
            "en": "Mandarin / Cantonese / Sichuanese",
            "th": "Mandarin / Cantonese / Sichuanese",
            "vi": "Mandarin / Cantonese / Sichuanese",
            "id": "Mandarin / Cantonese / Sichuanese",
            "ms": "Mandarin / Cantonese / Sichuanese",
            "fil": "Mandarin / Cantonese / Sichuanese",
            "km": "Mandarin / Cantonese / Sichuanese",
            "lo": "Mandarin / Cantonese / Sichuanese",
            "my": "Mandarin / Cantonese / Sichuanese"
        ],
        "other.childMode.title": [
            "zh-CN": "儿童模式",
            "en": "Child mode",
            "th": "Child mode",
            "vi": "Child mode",
            "id": "Child mode",
            "ms": "Child mode",
            "fil": "Child mode",
            "km": "Child mode",
            "lo": "Child mode",
            "my": "Child mode"
        ],
        "other.childMode.on": [
            "zh-CN": "已开启 · 首页用小朋友的称呼",
            "en": "On · home screen uses a child-friendly greeting",
            "th": "On · home screen uses a child-friendly greeting",
            "vi": "On · home screen uses a child-friendly greeting",
            "id": "On · home screen uses a child-friendly greeting",
            "ms": "On · home screen uses a child-friendly greeting",
            "fil": "On · home screen uses a child-friendly greeting",
            "km": "On · home screen uses a child-friendly greeting",
            "lo": "On · home screen uses a child-friendly greeting",
            "my": "On · home screen uses a child-friendly greeting"
        ],
        "other.childMode.off": [
            "zh-CN": "给家里小朋友用（轻量版）",
            "en": "For children (lightweight)",
            "th": "For children (lightweight)",
            "vi": "For children (lightweight)",
            "id": "For children (lightweight)",
            "ms": "For children (lightweight)",
            "fil": "For children (lightweight)",
            "km": "For children (lightweight)",
            "lo": "For children (lightweight)",
            "my": "For children (lightweight)"
        ],
        "other.safety.title": [
            "zh-CN": "安全边界与能力说明",
            "en": "Safety boundaries and capabilities",
            "th": "Safety boundaries and capabilities",
            "vi": "Safety boundaries and capabilities",
            "id": "Safety boundaries and capabilities",
            "ms": "Safety boundaries and capabilities",
            "fil": "Safety boundaries and capabilities",
            "km": "Safety boundaries and capabilities",
            "lo": "Safety boundaries and capabilities",
            "my": "Safety boundaries and capabilities"
        ],
        "other.safety.desc": [
            "zh-CN": "AI 康养师能做什么、不做什么",
            "en": "What the AI coach does and does not do",
            "th": "What the AI coach does and does not do",
            "vi": "What the AI coach does and does not do",
            "id": "What the AI coach does and does not do",
            "ms": "What the AI coach does and does not do",
            "fil": "What the AI coach does and does not do",
            "km": "What the AI coach does and does not do",
            "lo": "What the AI coach does and does not do",
            "my": "What the AI coach does and does not do"
        ],
        "other.safety.body": [
            "zh-CN": "AI 康养师能做什么
看得懂检查报告、判断身体不适的轻重、给居家养护与体质调理建议、陪你说说话。

AI 康养师不做什么
不开药、不改医嘱、不下诊断结论、不推销保健品；出现急症请立即拨打 120。

隐私与来源
健康数据默认不共享，授权可随时撤回；关键建议标注参考来源与更新时间。",
            "en": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time.",
            "th": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time.",
            "vi": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time.",
            "id": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time.",
            "ms": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time.",
            "fil": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time.",
            "km": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time.",
            "lo": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time.",
            "my": "What the AI coach can do
Read check-up reports, gauge how serious a symptom is, suggest home care and constitution-based conditioning, and keep you company.

What the AI coach does not do
It does not prescribe, change medical orders, give diagnoses, or sell supplements. In an emergency, call 120 immediately.

Privacy and sources
Health data is not shared by default and permission can be withdrawn anytime; key advice includes its reference source and update time."
        ],
        "other.consent.title": [
            "zh-CN": "知情同意与安全",
            "en": "Consent and safety",
            "th": "Consent and safety",
            "vi": "Consent and safety",
            "id": "Consent and safety",
            "ms": "Consent and safety",
            "fil": "Consent and safety",
            "km": "Consent and safety",
            "lo": "Consent and safety",
            "my": "Consent and safety"
        ],
        "other.consent.desc": [
            "zh-CN": "查看、接受或撤回同意",
            "en": "Review, accept or withdraw consent",
            "th": "Review, accept or withdraw consent",
            "vi": "Review, accept or withdraw consent",
            "id": "Review, accept or withdraw consent",
            "ms": "Review, accept or withdraw consent",
            "fil": "Review, accept or withdraw consent",
            "km": "Review, accept or withdraw consent",
            "lo": "Review, accept or withdraw consent",
            "my": "Review, accept or withdraw consent"
        ],
        "other.background.title": [
            "zh-CN": "后台监测设置",
            "en": "Background monitoring",
            "th": "Background monitoring",
            "vi": "Background monitoring",
            "id": "Background monitoring",
            "ms": "Background monitoring",
            "fil": "Background monitoring",
            "km": "Background monitoring",
            "lo": "Background monitoring",
            "my": "Background monitoring"
        ],
        "other.background.desc": [
            "zh-CN": "保活 / 监测 / 同步",
            "en": "Keep-alive / monitoring / sync",
            "th": "Keep-alive / monitoring / sync",
            "vi": "Keep-alive / monitoring / sync",
            "id": "Keep-alive / monitoring / sync",
            "ms": "Keep-alive / monitoring / sync",
            "fil": "Keep-alive / monitoring / sync",
            "km": "Keep-alive / monitoring / sync",
            "lo": "Keep-alive / monitoring / sync",
            "my": "Keep-alive / monitoring / sync"
        ],
        "familycare.eyebrow": [
            "zh-CN": "FAMILY",
            "en": "FAMILY",
            "th": "FAMILY",
            "vi": "FAMILY",
            "id": "FAMILY",
            "ms": "FAMILY",
            "fil": "FAMILY",
            "km": "FAMILY",
            "lo": "FAMILY",
            "my": "FAMILY"
        ],
        "familycare.title": [
            "zh-CN": "家人留言与节日",
            "en": "Family messages and dates",
            "th": "Family messages and dates",
            "vi": "Family messages and dates",
            "id": "Family messages and dates",
            "ms": "Family messages and dates",
            "fil": "Family messages and dates",
            "km": "Family messages and dates",
            "lo": "Family messages and dates",
            "my": "Family messages and dates"
        ],
        "familycare.loading": [
            "zh-CN": "正在读取…",
            "en": "Loading…",
            "th": "Loading…",
            "vi": "Loading…",
            "id": "Loading…",
            "ms": "Loading…",
            "fil": "Loading…",
            "km": "Loading…",
            "lo": "Loading…",
            "my": "Loading…"
        ],
        "familycare.needLogin": [
            "zh-CN": "请先登录并选择家庭成员。",
            "en": "Please sign in and choose a family member.",
            "th": "Please sign in and choose a family member.",
            "vi": "Please sign in and choose a family member.",
            "id": "Please sign in and choose a family member.",
            "ms": "Please sign in and choose a family member.",
            "fil": "Please sign in and choose a family member.",
            "km": "Please sign in and choose a family member.",
            "lo": "Please sign in and choose a family member.",
            "my": "Please sign in and choose a family member."
        ],
        "familycare.messages": [
            "zh-CN": "家人留言",
            "en": "Family messages",
            "th": "Family messages",
            "vi": "Family messages",
            "id": "Family messages",
            "ms": "Family messages",
            "fil": "Family messages",
            "km": "Family messages",
            "lo": "Family messages",
            "my": "Family messages"
        ],
        "familycare.messages.empty": [
            "zh-CN": "还没有留言，先给家人说一句吧。",
            "en": "No messages yet. Leave one for your family.",
            "th": "No messages yet. Leave one for your family.",
            "vi": "No messages yet. Leave one for your family.",
            "id": "No messages yet. Leave one for your family.",
            "ms": "No messages yet. Leave one for your family.",
            "fil": "No messages yet. Leave one for your family.",
            "km": "No messages yet. Leave one for your family.",
            "lo": "No messages yet. Leave one for your family.",
            "my": "No messages yet. Leave one for your family."
        ],
        "familycare.messagesFailed": [
            "zh-CN": "留言读取失败",
            "en": "Failed to load messages",
            "th": "Failed to load messages",
            "vi": "Failed to load messages",
            "id": "Failed to load messages",
            "ms": "Failed to load messages",
            "fil": "Failed to load messages",
            "km": "Failed to load messages",
            "lo": "Failed to load messages",
            "my": "Failed to load messages"
        ],
        "familycare.inputHint": [
            "zh-CN": "给家人留一句话，比如：今天降温，记得加衣服",
            "en": "Leave a message, e.g. It's colder today, remember to dress warm",
            "th": "Leave a message, e.g. It's colder today, remember to dress warm",
            "vi": "Leave a message, e.g. It's colder today, remember to dress warm",
            "id": "Leave a message, e.g. It's colder today, remember to dress warm",
            "ms": "Leave a message, e.g. It's colder today, remember to dress warm",
            "fil": "Leave a message, e.g. It's colder today, remember to dress warm",
            "km": "Leave a message, e.g. It's colder today, remember to dress warm",
            "lo": "Leave a message, e.g. It's colder today, remember to dress warm",
            "my": "Leave a message, e.g. It's colder today, remember to dress warm"
        ],
        "familycare.send": [
            "zh-CN": "发出去",
            "en": "Send",
            "th": "Send",
            "vi": "Send",
            "id": "Send",
            "ms": "Send",
            "fil": "Send",
            "km": "Send",
            "lo": "Send",
            "my": "Send"
        ],
        "familycare.sending": [
            "zh-CN": "正在发送…",
            "en": "Sending…",
            "th": "Sending…",
            "vi": "Sending…",
            "id": "Sending…",
            "ms": "Sending…",
            "fil": "Sending…",
            "km": "Sending…",
            "lo": "Sending…",
            "my": "Sending…"
        ],
        "familycare.sent": [
            "zh-CN": "已发出，家人打开就能看到。",
            "en": "Sent. Your family will see it when they open the app.",
            "th": "Sent. Your family will see it when they open the app.",
            "vi": "Sent. Your family will see it when they open the app.",
            "id": "Sent. Your family will see it when they open the app.",
            "ms": "Sent. Your family will see it when they open the app.",
            "fil": "Sent. Your family will see it when they open the app.",
            "km": "Sent. Your family will see it when they open the app.",
            "lo": "Sent. Your family will see it when they open the app.",
            "my": "Sent. Your family will see it when they open the app."
        ],
        "familycare.sendFailed": [
            "zh-CN": "发送失败",
            "en": "Failed to send",
            "th": "Failed to send",
            "vi": "Failed to send",
            "id": "Failed to send",
            "ms": "Failed to send",
            "fil": "Failed to send",
            "km": "Failed to send",
            "lo": "Failed to send",
            "my": "Failed to send"
        ],
        "familycare.needText": [
            "zh-CN": "先写一句话再发",
            "en": "Write a message first",
            "th": "Write a message first",
            "vi": "Write a message first",
            "id": "Write a message first",
            "ms": "Write a message first",
            "fil": "Write a message first",
            "km": "Write a message first",
            "lo": "Write a message first",
            "my": "Write a message first"
        ],
        "familycare.family": [
            "zh-CN": "家人",
            "en": "Family",
            "th": "Family",
            "vi": "Family",
            "id": "Family",
            "ms": "Family",
            "fil": "Family",
            "km": "Family",
            "lo": "Family",
            "my": "Family"
        ],
        "familycare.celebrations": [
            "zh-CN": "即将到来（45 天内）",
            "en": "Coming up (within 45 days)",
            "th": "Coming up (within 45 days)",
            "vi": "Coming up (within 45 days)",
            "id": "Coming up (within 45 days)",
            "ms": "Coming up (within 45 days)",
            "fil": "Coming up (within 45 days)",
            "km": "Coming up (within 45 days)",
            "lo": "Coming up (within 45 days)",
            "my": "Coming up (within 45 days)"
        ],
        "familycare.celebrations.empty": [
            "zh-CN": "45 天内没有特别的节日或生日。",
            "en": "No special holidays or birthdays within 45 days.",
            "th": "No special holidays or birthdays within 45 days.",
            "vi": "No special holidays or birthdays within 45 days.",
            "id": "No special holidays or birthdays within 45 days.",
            "ms": "No special holidays or birthdays within 45 days.",
            "fil": "No special holidays or birthdays within 45 days.",
            "km": "No special holidays or birthdays within 45 days.",
            "lo": "No special holidays or birthdays within 45 days.",
            "my": "No special holidays or birthdays within 45 days."
        ],
        "familycare.celebrationsFailed": [
            "zh-CN": "节日读取失败",
            "en": "Failed to load holidays",
            "th": "Failed to load holidays",
            "vi": "Failed to load holidays",
            "id": "Failed to load holidays",
            "ms": "Failed to load holidays",
            "fil": "Failed to load holidays",
            "km": "Failed to load holidays",
            "lo": "Failed to load holidays",
            "my": "Failed to load holidays"
        ],
        "familycare.today": [
            "zh-CN": "今天",
            "en": "today",
            "th": "today",
            "vi": "today",
            "id": "today",
            "ms": "today",
            "fil": "today",
            "km": "today",
            "lo": "today",
            "my": "today"
        ],
        "familycare.daysLater": [
            "zh-CN": "天后",
            "en": "days later",
            "th": "days later",
            "vi": "days later",
            "id": "days later",
            "ms": "days later",
            "fil": "days later",
            "km": "days later",
            "lo": "days later",
            "my": "days later"
        ],
        "familycare.suggestion": [
            "zh-CN": "可以这样",
            "en": "Try this",
            "th": "Try this",
            "vi": "Try this",
            "id": "Try this",
            "ms": "Try this",
            "fil": "Try this",
            "km": "Try this",
            "lo": "Try this",
            "my": "Try this"
        ],
        "background.eyebrow": [
            "zh-CN": "BACKGROUND & MONITORING",
            "en": "BACKGROUND & MONITORING",
            "th": "BACKGROUND & MONITORING",
            "vi": "BACKGROUND & MONITORING",
            "id": "BACKGROUND & MONITORING",
            "ms": "BACKGROUND & MONITORING",
            "fil": "BACKGROUND & MONITORING",
            "km": "BACKGROUND & MONITORING",
            "lo": "BACKGROUND & MONITORING",
            "my": "BACKGROUND & MONITORING"
        ],
        "background.title": [
            "zh-CN": "后台监测与自启动",
            "en": "Background monitoring and auto-start",
            "th": "Background monitoring and auto-start",
            "vi": "Background monitoring and auto-start",
            "id": "Background monitoring and auto-start",
            "ms": "Background monitoring and auto-start",
            "fil": "Background monitoring and auto-start",
            "km": "Background monitoring and auto-start",
            "lo": "Background monitoring and auto-start",
            "my": "Background monitoring and auto-start"
        ],
        "background.intro": [
            "zh-CN": "本 App 需要后台运行才能实时同步智能穿戴设备数据并推送异常提醒。iOS 与 Android 机制不同：iOS **不支持自启动**，也没有电池优化白名单；请按下面三步允许一次即可。",
            "en": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once.",
            "th": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once.",
            "vi": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once.",
            "id": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once.",
            "ms": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once.",
            "fil": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once.",
            "km": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once.",
            "lo": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once.",
            "my": "The app needs to run in the background to sync wearable data and push alerts. iOS differs from Android: there is no auto-start and no battery-optimisation whitelist. Allow the three items below once."
        ],
        "background.notifications": [
            "zh-CN": "通知权限",
            "en": "Notifications",
            "th": "Notifications",
            "vi": "Notifications",
            "id": "Notifications",
            "ms": "Notifications",
            "fil": "Notifications",
            "km": "Notifications",
            "lo": "Notifications",
            "my": "Notifications"
        ],
        "background.bgRefresh": [
            "zh-CN": "后台 App 刷新",
            "en": "Background App Refresh",
            "th": "Background App Refresh",
            "vi": "Background App Refresh",
            "id": "Background App Refresh",
            "ms": "Background App Refresh",
            "fil": "Background App Refresh",
            "km": "Background App Refresh",
            "lo": "Background App Refresh",
            "my": "Background App Refresh"
        ],
        "background.autoStart": [
            "zh-CN": "自启动",
            "en": "Auto-start",
            "th": "Auto-start",
            "vi": "Auto-start",
            "id": "Auto-start",
            "ms": "Auto-start",
            "fil": "Auto-start",
            "km": "Auto-start",
            "lo": "Auto-start",
            "my": "Auto-start"
        ],
        "background.autoStartUnsupported": [
            "zh-CN": "iOS 不支持（无需设置）",
            "en": "Not supported on iOS (no setup needed)",
            "th": "Not supported on iOS (no setup needed)",
            "vi": "Not supported on iOS (no setup needed)",
            "id": "Not supported on iOS (no setup needed)",
            "ms": "Not supported on iOS (no setup needed)",
            "fil": "Not supported on iOS (no setup needed)",
            "km": "Not supported on iOS (no setup needed)",
            "lo": "Not supported on iOS (no setup needed)",
            "my": "Not supported on iOS (no setup needed)"
        ],
        "background.allowed": [
            "zh-CN": "已允许",
            "en": "Allowed",
            "th": "Allowed",
            "vi": "Allowed",
            "id": "Allowed",
            "ms": "Allowed",
            "fil": "Allowed",
            "km": "Allowed",
            "lo": "Allowed",
            "my": "Allowed"
        ],
        "background.notAllowed": [
            "zh-CN": "未允许",
            "en": "Not allowed",
            "th": "Not allowed",
            "vi": "Not allowed",
            "id": "Not allowed",
            "ms": "Not allowed",
            "fil": "Not allowed",
            "km": "Not allowed",
            "lo": "Not allowed",
            "my": "Not allowed"
        ],
        "background.sedentary.desc": [
            "zh-CN": "久坐提醒：08:00–21:30 连续无活动 60 分钟，通知 + 语音提醒起身走动。",
            "en": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move.",
            "th": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move.",
            "vi": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move.",
            "id": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move.",
            "ms": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move.",
            "fil": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move.",
            "km": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move.",
            "lo": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move.",
            "my": "Sedentary reminder: after 60 minutes of inactivity between 08:00 and 21:30, notify and voice-prompt you to move."
        ],
        "background.sedentary.enabled": [
            "zh-CN": "久坐监测提醒",
            "en": "Sedentary reminder",
            "th": "Sedentary reminder",
            "vi": "Sedentary reminder",
            "id": "Sedentary reminder",
            "ms": "Sedentary reminder",
            "fil": "Sedentary reminder",
            "km": "Sedentary reminder",
            "lo": "Sedentary reminder",
            "my": "Sedentary reminder"
        ],
        "background.sedentary.voice": [
            "zh-CN": "久坐语音播报",
            "en": "Sedentary voice prompt",
            "th": "Sedentary voice prompt",
            "vi": "Sedentary voice prompt",
            "id": "Sedentary voice prompt",
            "ms": "Sedentary voice prompt",
            "fil": "Sedentary voice prompt",
            "km": "Sedentary voice prompt",
            "lo": "Sedentary voice prompt",
            "my": "Sedentary voice prompt"
        ],
        "background.step1": [
            "zh-CN": "1）通知与横幅：允许通知，并打开「横幅」样式，否则收不到提醒。",
            "en": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive.",
            "th": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive.",
            "vi": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive.",
            "id": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive.",
            "ms": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive.",
            "fil": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive.",
            "km": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive.",
            "lo": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive.",
            "my": "1) Notifications and banners: allow notifications and enable banners, or alerts will not arrive."
        ],
        "background.step2": [
            "zh-CN": "2）后台 App 刷新：打开后会定期同步穿戴数据与位置。",
            "en": "2) Background App Refresh: enables periodic wearable and location sync.",
            "th": "2) Background App Refresh: enables periodic wearable and location sync.",
            "vi": "2) Background App Refresh: enables periodic wearable and location sync.",
            "id": "2) Background App Refresh: enables periodic wearable and location sync.",
            "ms": "2) Background App Refresh: enables periodic wearable and location sync.",
            "fil": "2) Background App Refresh: enables periodic wearable and location sync.",
            "km": "2) Background App Refresh: enables periodic wearable and location sync.",
            "lo": "2) Background App Refresh: enables periodic wearable and location sync.",
            "my": "2) Background App Refresh: enables periodic wearable and location sync."
        ],
        "background.step3": [
            "zh-CN": "3）定位权限：老人外出定位需要「使用 App 期间」或「始终」允许定位。",
            "en": "3) Location permission: elder location tracking needs While Using or Always.",
            "th": "3) Location permission: elder location tracking needs While Using or Always.",
            "vi": "3) Location permission: elder location tracking needs While Using or Always.",
            "id": "3) Location permission: elder location tracking needs While Using or Always.",
            "ms": "3) Location permission: elder location tracking needs While Using or Always.",
            "fil": "3) Location permission: elder location tracking needs While Using or Always.",
            "km": "3) Location permission: elder location tracking needs While Using or Always.",
            "lo": "3) Location permission: elder location tracking needs While Using or Always.",
            "my": "3) Location permission: elder location tracking needs While Using or Always."
        ],
        "background.openNotifications": [
            "zh-CN": "打开通知设置",
            "en": "Open notification settings",
            "th": "Open notification settings",
            "vi": "Open notification settings",
            "id": "Open notification settings",
            "ms": "Open notification settings",
            "fil": "Open notification settings",
            "km": "Open notification settings",
            "lo": "Open notification settings",
            "my": "Open notification settings"
        ],
        "background.openBackgroundRefresh": [
            "zh-CN": "打开后台刷新设置",
            "en": "Open background refresh settings",
            "th": "Open background refresh settings",
            "vi": "Open background refresh settings",
            "id": "Open background refresh settings",
            "ms": "Open background refresh settings",
            "fil": "Open background refresh settings",
            "km": "Open background refresh settings",
            "lo": "Open background refresh settings",
            "my": "Open background refresh settings"
        ],
        "background.openLocationSettings": [
            "zh-CN": "打开定位权限设置",
            "en": "Open location settings",
            "th": "Open location settings",
            "vi": "Open location settings",
            "id": "Open location settings",
            "ms": "Open location settings",
            "fil": "Open location settings",
            "km": "Open location settings",
            "lo": "Open location settings",
            "my": "Open location settings"
        ],
        "background.tips": [
            "zh-CN": "提示：iOS 无法保证 100% 常驻后台；系统在低电量或长期不用时可能暂停后台刷新。重要的健康提醒仍会通过通知补发，请保持通知权限开启。",
            "en": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled.",
            "th": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled.",
            "vi": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled.",
            "id": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled.",
            "ms": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled.",
            "fil": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled.",
            "km": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled.",
            "lo": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled.",
            "my": "Note: iOS cannot guarantee permanent background execution; the system may pause refresh at low battery or after long inactivity. Important health alerts are still delivered by notification — keep notifications enabled."
        ],
        "escalate.eyebrow": [
            "zh-CN": "SUPPORT",
            "en": "SUPPORT",
            "th": "SUPPORT",
            "vi": "SUPPORT",
            "id": "SUPPORT",
            "ms": "SUPPORT",
            "fil": "SUPPORT",
            "km": "SUPPORT",
            "lo": "SUPPORT",
            "my": "SUPPORT"
        ],
        "escalate.title": [
            "zh-CN": "需要支持与转接",
            "en": "Support and handover",
            "th": "Support and handover",
            "vi": "Support and handover",
            "id": "Support and handover",
            "ms": "Support and handover",
            "fil": "Support and handover",
            "km": "Support and handover",
            "lo": "Support and handover",
            "my": "Support and handover"
        ],
        "escalate.subtitle": [
            "zh-CN": "转人工 · 安全求助",
            "en": "Human handover · safety help",
            "th": "Human handover · safety help",
            "vi": "Human handover · safety help",
            "id": "Human handover · safety help",
            "ms": "Human handover · safety help",
            "fil": "Human handover · safety help",
            "km": "Human handover · safety help",
            "lo": "Human handover · safety help",
            "my": "Human handover · safety help"
        ],
        "escalate.safety": [
            "zh-CN": "如果正在发生紧急危险，请立即拨打 120；如有自伤风险，请拨打 12356 或联系身边可信任的人。",
            "en": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust.",
            "th": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust.",
            "vi": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust.",
            "id": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust.",
            "ms": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust.",
            "fil": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust.",
            "km": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust.",
            "lo": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust.",
            "my": "If you are in immediate danger, call 120 now. If you are at risk of self-harm, call 12356 or reach someone you trust."
        ],
        "escalate.level.title": [
            "zh-CN": "我想申请",
            "en": "I would like to request",
            "th": "I would like to request",
            "vi": "I would like to request",
            "id": "I would like to request",
            "ms": "I would like to request",
            "fil": "I would like to request",
            "km": "I would like to request",
            "lo": "I would like to request",
            "my": "I would like to request"
        ],
        "escalate.level.urgent": [
            "zh-CN": "尽快",
            "en": "As soon as possible",
            "th": "As soon as possible",
            "vi": "As soon as possible",
            "id": "As soon as possible",
            "ms": "As soon as possible",
            "fil": "As soon as possible",
            "km": "As soon as possible",
            "lo": "As soon as possible",
            "my": "As soon as possible"
        ],
        "escalate.level.crisis": [
            "zh-CN": "心理危机",
            "en": "Psychological crisis",
            "th": "Psychological crisis",
            "vi": "Psychological crisis",
            "id": "Psychological crisis",
            "ms": "Psychological crisis",
            "fil": "Psychological crisis",
            "km": "Psychological crisis",
            "lo": "Psychological crisis",
            "my": "Psychological crisis"
        ],
        "escalate.reason.hint": [
            "zh-CN": "现在最需要帮助的是什么？",
            "en": "What do you need help with most right now?",
            "th": "What do you need help with most right now?",
            "vi": "What do you need help with most right now?",
            "id": "What do you need help with most right now?",
            "ms": "What do you need help with most right now?",
            "fil": "What do you need help with most right now?",
            "km": "What do you need help with most right now?",
            "lo": "What do you need help with most right now?",
            "my": "What do you need help with most right now?"
        ],
        "escalate.contact.hint": [
            "zh-CN": "联系电话（选填，方便康养师联系）",
            "en": "Contact phone (optional, so a coach can reach you)",
            "th": "Contact phone (optional, so a coach can reach you)",
            "vi": "Contact phone (optional, so a coach can reach you)",
            "id": "Contact phone (optional, so a coach can reach you)",
            "ms": "Contact phone (optional, so a coach can reach you)",
            "fil": "Contact phone (optional, so a coach can reach you)",
            "km": "Contact phone (optional, so a coach can reach you)",
            "lo": "Contact phone (optional, so a coach can reach you)",
            "my": "Contact phone (optional, so a coach can reach you)"
        ],
        "escalate.submit": [
            "zh-CN": "提交求助",
            "en": "Submit request",
            "th": "Submit request",
            "vi": "Submit request",
            "id": "Submit request",
            "ms": "Submit request",
            "fil": "Submit request",
            "km": "Submit request",
            "lo": "Submit request",
            "my": "Submit request"
        ],
        "escalate.submitting": [
            "zh-CN": "正在提交…",
            "en": "Submitting…",
            "th": "Submitting…",
            "vi": "Submitting…",
            "id": "Submitting…",
            "ms": "Submitting…",
            "fil": "Submitting…",
            "km": "Submitting…",
            "lo": "Submitting…",
            "my": "Submitting…"
        ],
        "escalate.creating": [
            "zh-CN": "正在提交求助…",
            "en": "Submitting your request…",
            "th": "Submitting your request…",
            "vi": "Submitting your request…",
            "id": "Submitting your request…",
            "ms": "Submitting your request…",
            "fil": "Submitting your request…",
            "km": "Submitting your request…",
            "lo": "Submitting your request…",
            "my": "Submitting your request…"
        ],
        "escalate.created": [
            "zh-CN": "已提交，工单号",
            "en": "Submitted. Ticket",
            "th": "Submitted. Ticket",
            "vi": "Submitted. Ticket",
            "id": "Submitted. Ticket",
            "ms": "Submitted. Ticket",
            "fil": "Submitted. Ticket",
            "km": "Submitted. Ticket",
            "lo": "Submitted. Ticket",
            "my": "Submitted. Ticket"
        ],
        "escalate.createdFallback": [
            "zh-CN": "已创建",
            "en": "created",
            "th": "created",
            "vi": "created",
            "id": "created",
            "ms": "created",
            "fil": "created",
            "km": "created",
            "lo": "created",
            "my": "created"
        ],
        "escalate.needReason": [
            "zh-CN": "请先写下需要帮助的内容",
            "en": "Please describe what you need help with",
            "th": "Please describe what you need help with",
            "vi": "Please describe what you need help with",
            "id": "Please describe what you need help with",
            "ms": "Please describe what you need help with",
            "fil": "Please describe what you need help with",
            "km": "Please describe what you need help with",
            "lo": "Please describe what you need help with",
            "my": "Please describe what you need help with"
        ],
        "escalate.mine.title": [
            "zh-CN": "我的求助记录",
            "en": "My requests",
            "th": "My requests",
            "vi": "My requests",
            "id": "My requests",
            "ms": "My requests",
            "fil": "My requests",
            "km": "My requests",
            "lo": "My requests",
            "my": "My requests"
        ],
        "escalate.mine.empty": [
            "zh-CN": "还没有求助记录。遇到需要支持的时候，可以在这里提交。",
            "en": "No requests yet. Submit one here when you need support.",
            "th": "No requests yet. Submit one here when you need support.",
            "vi": "No requests yet. Submit one here when you need support.",
            "id": "No requests yet. Submit one here when you need support.",
            "ms": "No requests yet. Submit one here when you need support.",
            "fil": "No requests yet. Submit one here when you need support.",
            "km": "No requests yet. Submit one here when you need support.",
            "lo": "No requests yet. Submit one here when you need support.",
            "my": "No requests yet. Submit one here when you need support."
        ],
        "escalate.mine.reasonFallback": [
            "zh-CN": "求助申请",
            "en": "Support request",
            "th": "Support request",
            "vi": "Support request",
            "id": "Support request",
            "ms": "Support request",
            "fil": "Support request",
            "km": "Support request",
            "lo": "Support request",
            "my": "Support request"
        ],
        "escalate.status": [
            "zh-CN": "状态",
            "en": "Status",
            "th": "Status",
            "vi": "Status",
            "id": "Status",
            "ms": "Status",
            "fil": "Status",
            "km": "Status",
            "lo": "Status",
            "my": "Status"
        ],
        "escalate.status.pending": [
            "zh-CN": "待处理",
            "en": "Pending",
            "th": "Pending",
            "vi": "Pending",
            "id": "Pending",
            "ms": "Pending",
            "fil": "Pending",
            "km": "Pending",
            "lo": "Pending",
            "my": "Pending"
        ],
        "escalate.status.inProgress": [
            "zh-CN": "处理中",
            "en": "In progress",
            "th": "In progress",
            "vi": "In progress",
            "id": "In progress",
            "ms": "In progress",
            "fil": "In progress",
            "km": "In progress",
            "lo": "In progress",
            "my": "In progress"
        ],
        "escalate.status.done": [
            "zh-CN": "已处理",
            "en": "Resolved",
            "th": "Resolved",
            "vi": "Resolved",
            "id": "Resolved",
            "ms": "Resolved",
            "fil": "Resolved",
            "km": "Resolved",
            "lo": "Resolved",
            "my": "Resolved"
        ],
        "escalate.status.processing": [
            "zh-CN": "处理中",
            "en": "In progress",
            "th": "In progress",
            "vi": "In progress",
            "id": "In progress",
            "ms": "In progress",
            "fil": "In progress",
            "km": "In progress",
            "lo": "In progress",
            "my": "In progress"
        ],
        "loc.home.eyebrow": [
            "zh-CN": "ELDER LOCATION",
            "en": "ELDER LOCATION",
            "th": "ELDER LOCATION",
            "vi": "ELDER LOCATION",
            "id": "ELDER LOCATION",
            "ms": "ELDER LOCATION",
            "fil": "ELDER LOCATION",
            "km": "ELDER LOCATION",
            "lo": "ELDER LOCATION",
            "my": "ELDER LOCATION"
        ],
        "loc.home.title": [
            "zh-CN": "外出定位",
            "en": "Elder location",
            "th": "Elder location",
            "vi": "Elder location",
            "id": "Elder location",
            "ms": "Elder location",
            "fil": "Elder location",
            "km": "Elder location",
            "lo": "Elder location",
            "my": "Elder location"
        ],
        "loc.home.intro": [
            "zh-CN": "开启后按设置的间隔记录位置；离开家 100 米开始采集轨迹，离开提醒半径时通知家人。",
            "en": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left.",
            "th": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left.",
            "vi": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left.",
            "id": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left.",
            "ms": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left.",
            "fil": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left.",
            "km": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left.",
            "lo": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left.",
            "my": "Once enabled, location is recorded at the configured interval. Tracking starts 100 m from home, and family is notified when the alert radius is left."
        ],
        "loc.home.settings": [
            "zh-CN": "外出设置",
            "en": "Location settings",
            "th": "Location settings",
            "vi": "Location settings",
            "id": "Location settings",
            "ms": "Location settings",
            "fil": "Location settings",
            "km": "Location settings",
            "lo": "Location settings",
            "my": "Location settings"
        ],
        "loc.home.settings.desc": [
            "zh-CN": "开启开关、家庭位置、提醒半径、记录间隔",
            "en": "Toggle, home location, alert radius, record interval",
            "th": "Toggle, home location, alert radius, record interval",
            "vi": "Toggle, home location, alert radius, record interval",
            "id": "Toggle, home location, alert radius, record interval",
            "ms": "Toggle, home location, alert radius, record interval",
            "fil": "Toggle, home location, alert radius, record interval",
            "km": "Toggle, home location, alert radius, record interval",
            "lo": "Toggle, home location, alert radius, record interval",
            "my": "Toggle, home location, alert radius, record interval"
        ],
        "loc.home.records": [
            "zh-CN": "外出记录",
            "en": "Location records",
            "th": "Location records",
            "vi": "Location records",
            "id": "Location records",
            "ms": "Location records",
            "fil": "Location records",
            "km": "Location records",
            "lo": "Location records",
            "my": "Location records"
        ],
        "loc.home.records.desc": [
            "zh-CN": "按日期查看移动轨迹与具体地点",
            "en": "Browse movement tracks and places by date",
            "th": "Browse movement tracks and places by date",
            "vi": "Browse movement tracks and places by date",
            "id": "Browse movement tracks and places by date",
            "ms": "Browse movement tracks and places by date",
            "fil": "Browse movement tracks and places by date",
            "km": "Browse movement tracks and places by date",
            "lo": "Browse movement tracks and places by date",
            "my": "Browse movement tracks and places by date"
        ],
        "loc.home.note": [
            "zh-CN": "轨迹仅用于家庭看护；离家 100 米后才开始记录，按设置间隔最多一条。",
            "en": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval.",
            "th": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval.",
            "vi": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval.",
            "id": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval.",
            "ms": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval.",
            "fil": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval.",
            "km": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval.",
            "lo": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval.",
            "my": "Tracks are used for family care only. Recording starts 100 m from home, at most one per configured interval."
        ],
        "anomaly.eyebrow": [
            "zh-CN": "HEALTH ALERT",
            "en": "HEALTH ALERT",
            "th": "HEALTH ALERT",
            "vi": "HEALTH ALERT",
            "id": "HEALTH ALERT",
            "ms": "HEALTH ALERT",
            "fil": "HEALTH ALERT",
            "km": "HEALTH ALERT",
            "lo": "HEALTH ALERT",
            "my": "HEALTH ALERT"
        ],
        "anomaly.title": [
            "zh-CN": "健康异常提醒",
            "en": "Health alert",
            "th": "Health alert",
            "vi": "Health alert",
            "id": "Health alert",
            "ms": "Health alert",
            "fil": "Health alert",
            "km": "Health alert",
            "lo": "Health alert",
            "my": "Health alert"
        ],
        "anomaly.note": [
            "zh-CN": "本提醒来自穿戴设备数据，仅作健康参考，不构成医疗诊断；如有明显不适请及时就医。",
            "en": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell.",
            "th": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell.",
            "vi": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell.",
            "id": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell.",
            "ms": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell.",
            "fil": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell.",
            "km": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell.",
            "lo": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell.",
            "my": "This alert comes from wearable data and is for reference only, not a diagnosis. Seek medical care if you feel unwell."
        ],
        "anomaly.ack": [
            "zh-CN": "知道了",
            "en": "Got it",
            "th": "Got it",
            "vi": "Got it",
            "id": "Got it",
            "ms": "Got it",
            "fil": "Got it",
            "km": "Got it",
            "lo": "Got it",
            "my": "Got it"
        ],
        "anomaly.detail": [
            "zh-CN": "查看指标详情",
            "en": "View metric details",
            "th": "View metric details",
            "vi": "View metric details",
            "id": "View metric details",
            "ms": "View metric details",
            "fil": "View metric details",
            "km": "View metric details",
            "lo": "View metric details",
            "my": "View metric details"
        ],
        "anomaly.detailPrompt": [
            "zh-CN": "帮我看看这个异常指标，结合我的档案说说需要注意什么：",
            "en": "Help me understand this abnormal reading with my profile and what to watch for: ",
            "th": "Help me understand this abnormal reading with my profile and what to watch for: ",
            "vi": "Help me understand this abnormal reading with my profile and what to watch for: ",
            "id": "Help me understand this abnormal reading with my profile and what to watch for: ",
            "ms": "Help me understand this abnormal reading with my profile and what to watch for: ",
            "fil": "Help me understand this abnormal reading with my profile and what to watch for: ",
            "km": "Help me understand this abnormal reading with my profile and what to watch for: ",
            "lo": "Help me understand this abnormal reading with my profile and what to watch for: ",
            "my": "Help me understand this abnormal reading with my profile and what to watch for: "
        ],
        "wake.eyebrow": [
            "zh-CN": "VOICE · WAKE WORD",
            "en": "VOICE · WAKE WORD",
            "th": "VOICE · WAKE WORD",
            "vi": "VOICE · WAKE WORD",
            "id": "VOICE · WAKE WORD",
            "ms": "VOICE · WAKE WORD",
            "fil": "VOICE · WAKE WORD",
            "km": "VOICE · WAKE WORD",
            "lo": "VOICE · WAKE WORD",
            "my": "VOICE · WAKE WORD"
        ],
        "wake.title": [
            "zh-CN": "自定义唤醒词",
            "en": "Custom wake word",
            "th": "Custom wake word",
            "vi": "Custom wake word",
            "id": "Custom wake word",
            "ms": "Custom wake word",
            "fil": "Custom wake word",
            "km": "Custom wake word",
            "lo": "Custom wake word",
            "my": "Custom wake word"
        ],
        "wake.intro": [
            "zh-CN": "每个账号可单独设置；保存后立即生效。默认：「你好小安」/「本轮结束」。",
            "en": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\".",
            "th": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\".",
            "vi": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\".",
            "id": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\".",
            "ms": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\".",
            "fil": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\".",
            "km": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\".",
            "lo": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\".",
            "my": "Each account can set its own. Takes effect immediately after saving. Defaults: \"你好小安\" / \"本轮结束\"."
        ],
        "wake.guard": [
            "zh-CN": "唤醒守护：已锁定常驻后台；语音说「结束/退下」只结束本轮对话，不会关闭唤醒。",
            "en": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off.",
            "th": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off.",
            "vi": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off.",
            "id": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off.",
            "ms": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off.",
            "fil": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off.",
            "km": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off.",
            "lo": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off.",
            "my": "Wake guard: always-on is locked. Saying \"end/step back\" only ends the current turn and never turns wake-up off."
        ],
        "wake.relock": [
            "zh-CN": "重新锁定唤醒",
            "en": "Re-lock wake-up",
            "th": "Re-lock wake-up",
            "vi": "Re-lock wake-up",
            "id": "Re-lock wake-up",
            "ms": "Re-lock wake-up",
            "fil": "Re-lock wake-up",
            "km": "Re-lock wake-up",
            "lo": "Re-lock wake-up",
            "my": "Re-lock wake-up"
        ],
        "wake.relocked": [
            "zh-CN": "已锁定唤醒：后台常驻，语音「结束」不再关闭唤醒",
            "en": "Wake-up locked: stays resident, and saying \"end\" no longer disables it.",
            "th": "Wake-up locked: stays resident, and saying \"end\" no longer disables it.",
            "vi": "Wake-up locked: stays resident, and saying \"end\" no longer disables it.",
            "id": "Wake-up locked: stays resident, and saying \"end\" no longer disables it.",
            "ms": "Wake-up locked: stays resident, and saying \"end\" no longer disables it.",
            "fil": "Wake-up locked: stays resident, and saying \"end\" no longer disables it.",
            "km": "Wake-up locked: stays resident, and saying \"end\" no longer disables it.",
            "lo": "Wake-up locked: stays resident, and saying \"end\" no longer disables it.",
            "my": "Wake-up locked: stays resident, and saying \"end\" no longer disables it."
        ],
        "wake.wake.label": [
            "zh-CN": "自定义唤醒词",
            "en": "Custom wake word",
            "th": "Custom wake word",
            "vi": "Custom wake word",
            "id": "Custom wake word",
            "ms": "Custom wake word",
            "fil": "Custom wake word",
            "km": "Custom wake word",
            "lo": "Custom wake word",
            "my": "Custom wake word"
        ],
        "wake.wake.hint": [
            "zh-CN": "例如：你好小安、小玉、阿福",
            "en": "e.g. 你好小安, 小玉, 阿福",
            "th": "e.g. 你好小安, 小玉, 阿福",
            "vi": "e.g. 你好小安, 小玉, 阿福",
            "id": "e.g. 你好小安, 小玉, 阿福",
            "ms": "e.g. 你好小安, 小玉, 阿福",
            "fil": "e.g. 你好小安, 小玉, 阿福",
            "km": "e.g. 你好小安, 小玉, 阿福",
            "lo": "e.g. 你好小安, 小玉, 阿福",
            "my": "e.g. 你好小安, 小玉, 阿福"
        ],
        "wake.wake.default": [
            "zh-CN": "你好小安",
            "en": "你好小安",
            "th": "你好小安",
            "vi": "你好小安",
            "id": "你好小安",
            "ms": "你好小安",
            "fil": "你好小安",
            "km": "你好小安",
            "lo": "你好小安",
            "my": "你好小安"
        ],
        "wake.end.label": [
            "zh-CN": "自定义结束语",
            "en": "Custom end phrase",
            "th": "Custom end phrase",
            "vi": "Custom end phrase",
            "id": "Custom end phrase",
            "ms": "Custom end phrase",
            "fil": "Custom end phrase",
            "km": "Custom end phrase",
            "lo": "Custom end phrase",
            "my": "Custom end phrase"
        ],
        "wake.end.hint": [
            "zh-CN": "例如：本轮结束、小安退下、睡了",
            "en": "e.g. 本轮结束, 小安退下, 睡了",
            "th": "e.g. 本轮结束, 小安退下, 睡了",
            "vi": "e.g. 本轮结束, 小安退下, 睡了",
            "id": "e.g. 本轮结束, 小安退下, 睡了",
            "ms": "e.g. 本轮结束, 小安退下, 睡了",
            "fil": "e.g. 本轮结束, 小安退下, 睡了",
            "km": "e.g. 本轮结束, 小安退下, 睡了",
            "lo": "e.g. 本轮结束, 小安退下, 睡了",
            "my": "e.g. 本轮结束, 小安退下, 睡了"
        ],
        "wake.end.default": [
            "zh-CN": "本轮结束",
            "en": "本轮结束",
            "th": "本轮结束",
            "vi": "本轮结束",
            "id": "本轮结束",
            "ms": "本轮结束",
            "fil": "本轮结束",
            "km": "本轮结束",
            "lo": "本轮结束",
            "my": "本轮结束"
        ],
        "wake.reset": [
            "zh-CN": "恢复默认",
            "en": "Restore defaults",
            "th": "Restore defaults",
            "vi": "Restore defaults",
            "id": "Restore defaults",
            "ms": "Restore defaults",
            "fil": "Restore defaults",
            "km": "Restore defaults",
            "lo": "Restore defaults",
            "my": "Restore defaults"
        ],
        "wake.save": [
            "zh-CN": "保存唤醒词",
            "en": "Save wake word",
            "th": "Save wake word",
            "vi": "Save wake word",
            "id": "Save wake word",
            "ms": "Save wake word",
            "fil": "Save wake word",
            "km": "Save wake word",
            "lo": "Save wake word",
            "my": "Save wake word"
        ],
        "wake.saved": [
            "zh-CN": "已保存",
            "en": "Saved",
            "th": "Saved",
            "vi": "Saved",
            "id": "Saved",
            "ms": "Saved",
            "fil": "Saved",
            "km": "Saved",
            "lo": "Saved",
            "my": "Saved"
        ],
        "wake.wakeTooShort": [
            "zh-CN": "唤醒词至少 2 个字",
            "en": "Wake word needs at least 2 characters",
            "th": "Wake word needs at least 2 characters",
            "vi": "Wake word needs at least 2 characters",
            "id": "Wake word needs at least 2 characters",
            "ms": "Wake word needs at least 2 characters",
            "fil": "Wake word needs at least 2 characters",
            "km": "Wake word needs at least 2 characters",
            "lo": "Wake word needs at least 2 characters",
            "my": "Wake word needs at least 2 characters"
        ],
        "wake.endTooShort": [
            "zh-CN": "结束语至少 2 个字",
            "en": "End phrase needs at least 2 characters",
            "th": "End phrase needs at least 2 characters",
            "vi": "End phrase needs at least 2 characters",
            "id": "End phrase needs at least 2 characters",
            "ms": "End phrase needs at least 2 characters",
            "fil": "End phrase needs at least 2 characters",
            "km": "End phrase needs at least 2 characters",
            "lo": "End phrase needs at least 2 characters",
            "my": "End phrase needs at least 2 characters"
        ],
        "probe.eyebrow": [
            "zh-CN": "CAPABILITY PROBE",
            "en": "CAPABILITY PROBE",
            "th": "CAPABILITY PROBE",
            "vi": "CAPABILITY PROBE",
            "id": "CAPABILITY PROBE",
            "ms": "CAPABILITY PROBE",
            "fil": "CAPABILITY PROBE",
            "km": "CAPABILITY PROBE",
            "lo": "CAPABILITY PROBE",
            "my": "CAPABILITY PROBE"
        ],
        "probe.title": [
            "zh-CN": "设备能力探测",
            "en": "Device capability probe",
            "th": "Device capability probe",
            "vi": "Device capability probe",
            "id": "Device capability probe",
            "ms": "Device capability probe",
            "fil": "Device capability probe",
            "km": "Device capability probe",
            "lo": "Device capability probe",
            "my": "Device capability probe"
        ],
        "probe.intro": [
            "zh-CN": "只读探测：读取当前设备身份与已缓存能力位，不绑定、不上报、不改设置。",
            "en": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed.",
            "th": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed.",
            "vi": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed.",
            "id": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed.",
            "ms": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed.",
            "fil": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed.",
            "km": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed.",
            "lo": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed.",
            "my": "Read-only probe: shows the current device identity and cached capabilities. Nothing is bound, uploaded or changed."
        ],
        "probe.readNow": [
            "zh-CN": "重新读取",
            "en": "Probe again",
            "th": "Probe again",
            "vi": "Probe again",
            "id": "Probe again",
            "ms": "Probe again",
            "fil": "Probe again",
            "km": "Probe again",
            "lo": "Probe again",
            "my": "Probe again"
        ],
        "probe.reading": [
            "zh-CN": "正在读取…",
            "en": "Probing…",
            "th": "Probing…",
            "vi": "Probing…",
            "id": "Probing…",
            "ms": "Probing…",
            "fil": "Probing…",
            "km": "Probing…",
            "lo": "Probing…",
            "my": "Probing…"
        ],
        "probe.result": [
            "zh-CN": "探测结果",
            "en": "Result",
            "th": "Result",
            "vi": "Result",
            "id": "Result",
            "ms": "Result",
            "fil": "Result",
            "km": "Result",
            "lo": "Result",
            "my": "Result"
        ],
        "probe.connecting": [
            "zh-CN": "正在读取设备信息…",
            "en": "Reading device information…",
            "th": "Reading device information…",
            "vi": "Reading device information…",
            "id": "Reading device information…",
            "ms": "Reading device information…",
            "fil": "Reading device information…",
            "km": "Reading device information…",
            "lo": "Reading device information…",
            "my": "Reading device information…"
        ],
        "probe.done": [
            "zh-CN": "读取完成（未绑定、未上报）。",
            "en": "Done (nothing bound or uploaded).",
            "th": "Done (nothing bound or uploaded).",
            "vi": "Done (nothing bound or uploaded).",
            "id": "Done (nothing bound or uploaded).",
            "ms": "Done (nothing bound or uploaded).",
            "fil": "Done (nothing bound or uploaded).",
            "km": "Done (nothing bound or uploaded).",
            "lo": "Done (nothing bound or uploaded).",
            "my": "Done (nothing bound or uploaded)."
        ],
        "probe.note": [
            "zh-CN": "说明：iOS 未接入玉成 SDK，因此不展示厂商私有能力位；能力以设备连接后上报的 profile 为准。",
            "en": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection.",
            "th": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection.",
            "vi": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection.",
            "id": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection.",
            "ms": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection.",
            "fil": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection.",
            "km": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection.",
            "lo": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection.",
            "my": "Note: iOS does not include the Yucheng SDK, so vendor-private capability flags are not shown. Capabilities follow the profile reported after connection."
        ],
        "probe.item.bluetooth": [
            "zh-CN": "蓝牙授权",
            "en": "Bluetooth",
            "th": "Bluetooth",
            "vi": "Bluetooth",
            "id": "Bluetooth",
            "ms": "Bluetooth",
            "fil": "Bluetooth",
            "km": "Bluetooth",
            "lo": "Bluetooth",
            "my": "Bluetooth"
        ],
        "probe.item.devices": [
            "zh-CN": "已保存设备",
            "en": "Saved devices",
            "th": "Saved devices",
            "vi": "Saved devices",
            "id": "Saved devices",
            "ms": "Saved devices",
            "fil": "Saved devices",
            "km": "Saved devices",
            "lo": "Saved devices",
            "my": "Saved devices"
        ],
        "probe.item.profile": [
            "zh-CN": "当前画像",
            "en": "Current profile",
            "th": "Current profile",
            "vi": "Current profile",
            "id": "Current profile",
            "ms": "Current profile",
            "fil": "Current profile",
            "km": "Current profile",
            "lo": "Current profile",
            "my": "Current profile"
        ],
        "probe.item.password": [
            "zh-CN": "需要设备密码",
            "en": "Device password",
            "th": "Device password",
            "vi": "Device password",
            "id": "Device password",
            "ms": "Device password",
            "fil": "Device password",
            "km": "Device password",
            "lo": "Device password",
            "my": "Device password"
        ],
        "probe.item.connected": [
            "zh-CN": "当前连接",
            "en": "Connected",
            "th": "Connected",
            "vi": "Connected",
            "id": "Connected",
            "ms": "Connected",
            "fil": "Connected",
            "km": "Connected",
            "lo": "Connected",
            "my": "Connected"
        ],
        "probe.allowed": [
            "zh-CN": "已允许",
            "en": "Allowed",
            "th": "Allowed",
            "vi": "Allowed",
            "id": "Allowed",
            "ms": "Allowed",
            "fil": "Allowed",
            "km": "Allowed",
            "lo": "Allowed",
            "my": "Allowed"
        ],
        "probe.denied": [
            "zh-CN": "未允许",
            "en": "Not allowed",
            "th": "Not allowed",
            "vi": "Not allowed",
            "id": "Not allowed",
            "ms": "Not allowed",
            "fil": "Not allowed",
            "km": "Not allowed",
            "lo": "Not allowed",
            "my": "Not allowed"
        ],
        "probe.required": [
            "zh-CN": "需要",
            "en": "Required",
            "th": "Required",
            "vi": "Required",
            "id": "Required",
            "ms": "Required",
            "fil": "Required",
            "km": "Required",
            "lo": "Required",
            "my": "Required"
        ],
        "probe.notRequired": [
            "zh-CN": "不需要",
            "en": "Not required",
            "th": "Not required",
            "vi": "Not required",
            "id": "Not required",
            "ms": "Not required",
            "fil": "Not required",
            "km": "Not required",
            "lo": "Not required",
            "my": "Not required"
        ],
        "probe.yes": [
            "zh-CN": "是",
            "en": "Yes",
            "th": "Yes",
            "vi": "Yes",
            "id": "Yes",
            "ms": "Yes",
            "fil": "Yes",
            "km": "Yes",
            "lo": "Yes",
            "my": "Yes"
        ],
        "probe.no": [
            "zh-CN": "否",
            "en": "No",
            "th": "No",
            "vi": "No",
            "id": "No",
            "ms": "No",
            "fil": "No",
            "km": "No",
            "lo": "No",
            "my": "No"
        ],
        "coach.login.title": [
            "zh-CN": "康养师登录",
            "en": "Coach sign-in",
            "th": "Coach sign-in",
            "vi": "Coach sign-in",
            "id": "Coach sign-in",
            "ms": "Coach sign-in",
            "fil": "Coach sign-in",
            "km": "Coach sign-in",
            "lo": "Coach sign-in",
            "my": "Coach sign-in"
        ],
        "coach.login.subtitle": [
            "zh-CN": "专业端：用康养师账号登录后进入工作台",
            "en": "Professional: sign in with a coach account to open the workbench",
            "th": "Professional: sign in with a coach account to open the workbench",
            "vi": "Professional: sign in with a coach account to open the workbench",
            "id": "Professional: sign in with a coach account to open the workbench",
            "ms": "Professional: sign in with a coach account to open the workbench",
            "fil": "Professional: sign in with a coach account to open the workbench",
            "km": "Professional: sign in with a coach account to open the workbench",
            "lo": "Professional: sign in with a coach account to open the workbench",
            "my": "Professional: sign in with a coach account to open the workbench"
        ],
        "coach.login.account": [
            "zh-CN": "康养师账号（邮箱）",
            "en": "Coach account (email)",
            "th": "Coach account (email)",
            "vi": "Coach account (email)",
            "id": "Coach account (email)",
            "ms": "Coach account (email)",
            "fil": "Coach account (email)",
            "km": "Coach account (email)",
            "lo": "Coach account (email)",
            "my": "Coach account (email)"
        ],
        "coach.login.password": [
            "zh-CN": "密码",
            "en": "Password",
            "th": "Password",
            "vi": "Password",
            "id": "Password",
            "ms": "Password",
            "fil": "Password",
            "km": "Password",
            "lo": "Password",
            "my": "Password"
        ],
        "coach.login.submit": [
            "zh-CN": "登录工作台",
            "en": "Sign in",
            "th": "Sign in",
            "vi": "Sign in",
            "id": "Sign in",
            "ms": "Sign in",
            "fil": "Sign in",
            "km": "Sign in",
            "lo": "Sign in",
            "my": "Sign in"
        ],
        "coach.login.submitting": [
            "zh-CN": "正在登录…",
            "en": "Signing in…",
            "th": "Signing in…",
            "vi": "Signing in…",
            "id": "Signing in…",
            "ms": "Signing in…",
            "fil": "Signing in…",
            "km": "Signing in…",
            "lo": "Signing in…",
            "my": "Signing in…"
        ],
        "coach.login.switchToUser": [
            "zh-CN": "我是康养用户，去用户登录",
            "en": "I'm a user — go to user sign-in",
            "th": "I'm a user — go to user sign-in",
            "vi": "I'm a user — go to user sign-in",
            "id": "I'm a user — go to user sign-in",
            "ms": "I'm a user — go to user sign-in",
            "fil": "I'm a user — go to user sign-in",
            "km": "I'm a user — go to user sign-in",
            "lo": "I'm a user — go to user sign-in",
            "my": "I'm a user — go to user sign-in"
        ],
        "coach.login.noToken": [
            "zh-CN": "康养师登录失败：服务未返回登录凭证",
            "en": "Coach sign-in failed: no credential returned",
            "th": "Coach sign-in failed: no credential returned",
            "vi": "Coach sign-in failed: no credential returned",
            "id": "Coach sign-in failed: no credential returned",
            "ms": "Coach sign-in failed: no credential returned",
            "fil": "Coach sign-in failed: no credential returned",
            "km": "Coach sign-in failed: no credential returned",
            "lo": "Coach sign-in failed: no credential returned",
            "my": "Coach sign-in failed: no credential returned"
        ],
        "coach.login.failed": [
            "zh-CN": "登录失败",
            "en": "Sign-in failed",
            "th": "Sign-in failed",
            "vi": "Sign-in failed",
            "id": "Sign-in failed",
            "ms": "Sign-in failed",
            "fil": "Sign-in failed",
            "km": "Sign-in failed",
            "lo": "Sign-in failed",
            "my": "Sign-in failed"
        ],
        "coach.role": [
            "zh-CN": "康养师",
            "en": "Coach",
            "th": "Coach",
            "vi": "Coach",
            "id": "Coach",
            "ms": "Coach",
            "fil": "Coach",
            "km": "Coach",
            "lo": "Coach",
            "my": "Coach"
        ],
        "coach.welcome": [
            "zh-CN": "把每一次咨询跟好，也把每一次升级接住。",
            "en": "Follow through on every consultation and catch every escalation.",
            "th": "Follow through on every consultation and catch every escalation.",
            "vi": "Follow through on every consultation and catch every escalation.",
            "id": "Follow through on every consultation and catch every escalation.",
            "ms": "Follow through on every consultation and catch every escalation.",
            "fil": "Follow through on every consultation and catch every escalation.",
            "km": "Follow through on every consultation and catch every escalation.",
            "lo": "Follow through on every consultation and catch every escalation.",
            "my": "Follow through on every consultation and catch every escalation."
        ],
        "coach.syncing": [
            "zh-CN": "正在同步工作台数据…",
            "en": "Syncing workbench data…",
            "th": "Syncing workbench data…",
            "vi": "Syncing workbench data…",
            "id": "Syncing workbench data…",
            "ms": "Syncing workbench data…",
            "fil": "Syncing workbench data…",
            "km": "Syncing workbench data…",
            "lo": "Syncing workbench data…",
            "my": "Syncing workbench data…"
        ],
        "coach.synced": [
            "zh-CN": "工作台数据已同步",
            "en": "Workbench synced",
            "th": "Workbench synced",
            "vi": "Workbench synced",
            "id": "Workbench synced",
            "ms": "Workbench synced",
            "fil": "Workbench synced",
            "km": "Workbench synced",
            "lo": "Workbench synced",
            "my": "Workbench synced"
        ],
        "coach.syncedAt": [
            "zh-CN": "已更新",
            "en": "Updated",
            "th": "Updated",
            "vi": "Updated",
            "id": "Updated",
            "ms": "Updated",
            "fil": "Updated",
            "km": "Updated",
            "lo": "Updated",
            "my": "Updated"
        ],
        "coach.syncFailed": [
            "zh-CN": "同步失败",
            "en": "Sync failed",
            "th": "Sync failed",
            "vi": "Sync failed",
            "id": "Sync failed",
            "ms": "Sync failed",
            "fil": "Sync failed",
            "km": "Sync failed",
            "lo": "Sync failed",
            "my": "Sync failed"
        ],
        "coach.networkFailed": [
            "zh-CN": "网络请求失败",
            "en": "Network request failed",
            "th": "Network request failed",
            "vi": "Network request failed",
            "id": "Network request failed",
            "ms": "Network request failed",
            "fil": "Network request failed",
            "km": "Network request failed",
            "lo": "Network request failed",
            "my": "Network request failed"
        ],
        "coach.profileFailed": [
            "zh-CN": "资料读取失败",
            "en": "Failed to load profile",
            "th": "Failed to load profile",
            "vi": "Failed to load profile",
            "id": "Failed to load profile",
            "ms": "Failed to load profile",
            "fil": "Failed to load profile",
            "km": "Failed to load profile",
            "lo": "Failed to load profile",
            "my": "Failed to load profile"
        ],
        "coach.retry": [
            "zh-CN": "重试",
            "en": "Retry",
            "th": "Retry",
            "vi": "Retry",
            "id": "Retry",
            "ms": "Retry",
            "fil": "Retry",
            "km": "Retry",
            "lo": "Retry",
            "my": "Retry"
        ],
        "coach.overview": [
            "zh-CN": "工作台概览",
            "en": "Workbench overview",
            "th": "Workbench overview",
            "vi": "Workbench overview",
            "id": "Workbench overview",
            "ms": "Workbench overview",
            "fil": "Workbench overview",
            "km": "Workbench overview",
            "lo": "Workbench overview",
            "my": "Workbench overview"
        ],
        "coach.stat.pending": [
            "zh-CN": "待接咨询",
            "en": "Pending consultations",
            "th": "Pending consultations",
            "vi": "Pending consultations",
            "id": "Pending consultations",
            "ms": "Pending consultations",
            "fil": "Pending consultations",
            "km": "Pending consultations",
            "lo": "Pending consultations",
            "my": "Pending consultations"
        ],
        "coach.stat.pending.hint": [
            "zh-CN": "用户正在等待回应",
            "en": "Users are waiting for a reply",
            "th": "Users are waiting for a reply",
            "vi": "Users are waiting for a reply",
            "id": "Users are waiting for a reply",
            "ms": "Users are waiting for a reply",
            "fil": "Users are waiting for a reply",
            "km": "Users are waiting for a reply",
            "lo": "Users are waiting for a reply",
            "my": "Users are waiting for a reply"
        ],
        "coach.stat.active": [
            "zh-CN": "进行中",
            "en": "In progress",
            "th": "In progress",
            "vi": "In progress",
            "id": "In progress",
            "ms": "In progress",
            "fil": "In progress",
            "km": "In progress",
            "lo": "In progress",
            "my": "In progress"
        ],
        "coach.stat.active.hint": [
            "zh-CN": "已回复、待继续跟进",
            "en": "Replied, needs follow-up",
            "th": "Replied, needs follow-up",
            "vi": "Replied, needs follow-up",
            "id": "Replied, needs follow-up",
            "ms": "Replied, needs follow-up",
            "fil": "Replied, needs follow-up",
            "km": "Replied, needs follow-up",
            "lo": "Replied, needs follow-up",
            "my": "Replied, needs follow-up"
        ],
        "coach.stat.escOpen": [
            "zh-CN": "待处理工单",
            "en": "Open tickets",
            "th": "Open tickets",
            "vi": "Open tickets",
            "id": "Open tickets",
            "ms": "Open tickets",
            "fil": "Open tickets",
            "km": "Open tickets",
            "lo": "Open tickets",
            "my": "Open tickets"
        ],
        "coach.stat.escOpen.hint": [
            "zh-CN": "需要尽快响应",
            "en": "Respond as soon as possible",
            "th": "Respond as soon as possible",
            "vi": "Respond as soon as possible",
            "id": "Respond as soon as possible",
            "ms": "Respond as soon as possible",
            "fil": "Respond as soon as possible",
            "km": "Respond as soon as possible",
            "lo": "Respond as soon as possible",
            "my": "Respond as soon as possible"
        ],
        "coach.stat.escOverdue": [
            "zh-CN": "逾期工单",
            "en": "Overdue tickets",
            "th": "Overdue tickets",
            "vi": "Overdue tickets",
            "id": "Overdue tickets",
            "ms": "Overdue tickets",
            "fil": "Overdue tickets",
            "km": "Overdue tickets",
            "lo": "Overdue tickets",
            "my": "Overdue tickets"
        ],
        "coach.stat.escOverdue.hint": [
            "zh-CN": "已超过响应时限",
            "en": "Past the response deadline",
            "th": "Past the response deadline",
            "vi": "Past the response deadline",
            "id": "Past the response deadline",
            "ms": "Past the response deadline",
            "fil": "Past the response deadline",
            "km": "Past the response deadline",
            "lo": "Past the response deadline",
            "my": "Past the response deadline"
        ],
        "coach.emptyHint": [
            "zh-CN": "暂无待办，新的咨询或升级工单会出现在这里。",
            "en": "Nothing pending. New consultations or escalated tickets will appear here.",
            "th": "Nothing pending. New consultations or escalated tickets will appear here.",
            "vi": "Nothing pending. New consultations or escalated tickets will appear here.",
            "id": "Nothing pending. New consultations or escalated tickets will appear here.",
            "ms": "Nothing pending. New consultations or escalated tickets will appear here.",
            "fil": "Nothing pending. New consultations or escalated tickets will appear here.",
            "km": "Nothing pending. New consultations or escalated tickets will appear here.",
            "lo": "Nothing pending. New consultations or escalated tickets will appear here.",
            "my": "Nothing pending. New consultations or escalated tickets will appear here."
        ],
        "coach.escSummary": [
            "zh-CN": "工单概况",
            "en": "Ticket overview",
            "th": "Ticket overview",
            "vi": "Ticket overview",
            "id": "Ticket overview",
            "ms": "Ticket overview",
            "fil": "Ticket overview",
            "km": "Ticket overview",
            "lo": "Ticket overview",
            "my": "Ticket overview"
        ],
        "coach.esc.total": [
            "zh-CN": "工单",
            "en": "Tickets",
            "th": "Tickets",
            "vi": "Tickets",
            "id": "Tickets",
            "ms": "Tickets",
            "fil": "Tickets",
            "km": "Tickets",
            "lo": "Tickets",
            "my": "Tickets"
        ],
        "coach.esc.unit": [
            "zh-CN": "个",
            "en": "",
            "th": "",
            "vi": "",
            "id": "",
            "ms": "",
            "fil": "",
            "km": "",
            "lo": "",
            "my": ""
        ],
        "coach.esc.inProgress": [
            "zh-CN": "处理中",
            "en": "In progress",
            "th": "In progress",
            "vi": "In progress",
            "id": "In progress",
            "ms": "In progress",
            "fil": "In progress",
            "km": "In progress",
            "lo": "In progress",
            "my": "In progress"
        ],
        "coach.esc.closed": [
            "zh-CN": "已关闭该工单",
            "en": "Ticket closed",
            "th": "Ticket closed",
            "vi": "Ticket closed",
            "id": "Ticket closed",
            "ms": "Ticket closed",
            "fil": "Ticket closed",
            "km": "Ticket closed",
            "lo": "Ticket closed",
            "my": "Ticket closed"
        ],
        "coach.esc.overdue": [
            "zh-CN": "逾期",
            "en": "Overdue",
            "th": "Overdue",
            "vi": "Overdue",
            "id": "Overdue",
            "ms": "Overdue",
            "fil": "Overdue",
            "km": "Overdue",
            "lo": "Overdue",
            "my": "Overdue"
        ],
        "coach.shortcuts": [
            "zh-CN": "快捷入口",
            "en": "Shortcuts",
            "th": "Shortcuts",
            "vi": "Shortcuts",
            "id": "Shortcuts",
            "ms": "Shortcuts",
            "fil": "Shortcuts",
            "km": "Shortcuts",
            "lo": "Shortcuts",
            "my": "Shortcuts"
        ],
        "coach.entry.consultations": [
            "zh-CN": "咨询工作台",
            "en": "Consultation workbench",
            "th": "Consultation workbench",
            "vi": "Consultation workbench",
            "id": "Consultation workbench",
            "ms": "Consultation workbench",
            "fil": "Consultation workbench",
            "km": "Consultation workbench",
            "lo": "Consultation workbench",
            "my": "Consultation workbench"
        ],
        "coach.entry.consultations.desc": [
            "zh-CN": "查看待接咨询，进入问询或结束咨询",
            "en": "See pending consultations, join or close them",
            "th": "See pending consultations, join or close them",
            "vi": "See pending consultations, join or close them",
            "id": "See pending consultations, join or close them",
            "ms": "See pending consultations, join or close them",
            "fil": "See pending consultations, join or close them",
            "km": "See pending consultations, join or close them",
            "lo": "See pending consultations, join or close them",
            "my": "See pending consultations, join or close them"
        ],
        "coach.entry.escalations": [
            "zh-CN": "升级工单",
            "en": "Escalated tickets",
            "th": "Escalated tickets",
            "vi": "Escalated tickets",
            "id": "Escalated tickets",
            "ms": "Escalated tickets",
            "fil": "Escalated tickets",
            "km": "Escalated tickets",
            "lo": "Escalated tickets",
            "my": "Escalated tickets"
        ],
        "coach.entry.escalations.desc": [
            "zh-CN": "认领、流转工单，记录处理备注",
            "en": "Claim, move and annotate tickets",
            "th": "Claim, move and annotate tickets",
            "vi": "Claim, move and annotate tickets",
            "id": "Claim, move and annotate tickets",
            "ms": "Claim, move and annotate tickets",
            "fil": "Claim, move and annotate tickets",
            "km": "Claim, move and annotate tickets",
            "lo": "Claim, move and annotate tickets",
            "my": "Claim, move and annotate tickets"
        ],
        "coach.entry.profile": [
            "zh-CN": "我的资料",
            "en": "My profile",
            "th": "My profile",
            "vi": "My profile",
            "id": "My profile",
            "ms": "My profile",
            "fil": "My profile",
            "km": "My profile",
            "lo": "My profile",
            "my": "My profile"
        ],
        "coach.entry.profile.desc": [
            "zh-CN": "擅长领域、简介与认证状态",
            "en": "Specialty, bio and certification",
            "th": "Specialty, bio and certification",
            "vi": "Specialty, bio and certification",
            "id": "Specialty, bio and certification",
            "ms": "Specialty, bio and certification",
            "fil": "Specialty, bio and certification",
            "km": "Specialty, bio and certification",
            "lo": "Specialty, bio and certification",
            "my": "Specialty, bio and certification"
        ],
        "coach.logout": [
            "zh-CN": "退出登录",
            "en": "Sign out",
            "th": "Sign out",
            "vi": "Sign out",
            "id": "Sign out",
            "ms": "Sign out",
            "fil": "Sign out",
            "km": "Sign out",
            "lo": "Sign out",
            "my": "Sign out"
        ],
        "coach.logout.title": [
            "zh-CN": "退出康养师账号？",
            "en": "Sign out of the coach account?",
            "th": "Sign out of the coach account?",
            "vi": "Sign out of the coach account?",
            "id": "Sign out of the coach account?",
            "ms": "Sign out of the coach account?",
            "fil": "Sign out of the coach account?",
            "km": "Sign out of the coach account?",
            "lo": "Sign out of the coach account?",
            "my": "Sign out of the coach account?"
        ],
        "coach.logout.message": [
            "zh-CN": "退出后需要重新登录才能进入工作台。",
            "en": "You will need to sign in again to reopen the workbench.",
            "th": "You will need to sign in again to reopen the workbench.",
            "vi": "You will need to sign in again to reopen the workbench.",
            "id": "You will need to sign in again to reopen the workbench.",
            "ms": "You will need to sign in again to reopen the workbench.",
            "fil": "You will need to sign in again to reopen the workbench.",
            "km": "You will need to sign in again to reopen the workbench.",
            "lo": "You will need to sign in again to reopen the workbench.",
            "my": "You will need to sign in again to reopen the workbench."
        ],
        "coach.logout.confirm": [
            "zh-CN": "退出",
            "en": "Sign out",
            "th": "Sign out",
            "vi": "Sign out",
            "id": "Sign out",
            "ms": "Sign out",
            "fil": "Sign out",
            "km": "Sign out",
            "lo": "Sign out",
            "my": "Sign out"
        ],
        "coach.footer": [
            "zh-CN": "内容用于日常康养参考，不替代专业判断。",
            "en": "Content is for everyday care reference and does not replace professional judgement.",
            "th": "Content is for everyday care reference and does not replace professional judgement.",
            "vi": "Content is for everyday care reference and does not replace professional judgement.",
            "id": "Content is for everyday care reference and does not replace professional judgement.",
            "ms": "Content is for everyday care reference and does not replace professional judgement.",
            "fil": "Content is for everyday care reference and does not replace professional judgement.",
            "km": "Content is for everyday care reference and does not replace professional judgement.",
            "lo": "Content is for everyday care reference and does not replace professional judgement.",
            "my": "Content is for everyday care reference and does not replace professional judgement."
        ],
        "coach.online": [
            "zh-CN": "在线接单",
            "en": "Online",
            "th": "Online",
            "vi": "Online",
            "id": "Online",
            "ms": "Online",
            "fil": "Online",
            "km": "Online",
            "lo": "Online",
            "my": "Online"
        ],
        "coach.offline": [
            "zh-CN": "当前离线",
            "en": "Offline",
            "th": "Offline",
            "vi": "Offline",
            "id": "Offline",
            "ms": "Offline",
            "fil": "Offline",
            "km": "Offline",
            "lo": "Offline",
            "my": "Offline"
        ],
        "coach.tab.overview": [
            "zh-CN": "概览",
            "en": "Overview",
            "th": "Overview",
            "vi": "Overview",
            "id": "Overview",
            "ms": "Overview",
            "fil": "Overview",
            "km": "Overview",
            "lo": "Overview",
            "my": "Overview"
        ],
        "coach.tab.consultations": [
            "zh-CN": "咨询",
            "en": "Consults",
            "th": "Consults",
            "vi": "Consults",
            "id": "Consults",
            "ms": "Consults",
            "fil": "Consults",
            "km": "Consults",
            "lo": "Consults",
            "my": "Consults"
        ],
        "coach.tab.escalations": [
            "zh-CN": "工单",
            "en": "Tickets",
            "th": "Tickets",
            "vi": "Tickets",
            "id": "Tickets",
            "ms": "Tickets",
            "fil": "Tickets",
            "km": "Tickets",
            "lo": "Tickets",
            "my": "Tickets"
        ],
        "coach.tab.profile": [
            "zh-CN": "我的",
            "en": "Me",
            "th": "Me",
            "vi": "Me",
            "id": "Me",
            "ms": "Me",
            "fil": "Me",
            "km": "Me",
            "lo": "Me",
            "my": "Me"
        ],
        "coach.cert.approved": [
            "zh-CN": "已认证",
            "en": "Certified",
            "th": "Certified",
            "vi": "Certified",
            "id": "Certified",
            "ms": "Certified",
            "fil": "Certified",
            "km": "Certified",
            "lo": "Certified",
            "my": "Certified"
        ],
        "coach.cert.pending": [
            "zh-CN": "认证审核中",
            "en": "Under review",
            "th": "Under review",
            "vi": "Under review",
            "id": "Under review",
            "ms": "Under review",
            "fil": "Under review",
            "km": "Under review",
            "lo": "Under review",
            "my": "Under review"
        ],
        "coach.cert.rejected": [
            "zh-CN": "认证未通过",
            "en": "Not approved",
            "th": "Not approved",
            "vi": "Not approved",
            "id": "Not approved",
            "ms": "Not approved",
            "fil": "Not approved",
            "km": "Not approved",
            "lo": "Not approved",
            "my": "Not approved"
        ],
        "coach.cert.draft": [
            "zh-CN": "待认证",
            "en": "Not certified",
            "th": "Not certified",
            "vi": "Not certified",
            "id": "Not certified",
            "ms": "Not certified",
            "fil": "Not certified",
            "km": "Not certified",
            "lo": "Not certified",
            "my": "Not certified"
        ],
        "coach.consult.eyebrow": [
            "zh-CN": "CONSULTATIONS",
            "en": "CONSULTATIONS",
            "th": "CONSULTATIONS",
            "vi": "CONSULTATIONS",
            "id": "CONSULTATIONS",
            "ms": "CONSULTATIONS",
            "fil": "CONSULTATIONS",
            "km": "CONSULTATIONS",
            "lo": "CONSULTATIONS",
            "my": "CONSULTATIONS"
        ],
        "coach.consult.title": [
            "zh-CN": "咨询工作台",
            "en": "Consultation workbench",
            "th": "Consultation workbench",
            "vi": "Consultation workbench",
            "id": "Consultation workbench",
            "ms": "Consultation workbench",
            "fil": "Consultation workbench",
            "km": "Consultation workbench",
            "lo": "Consultation workbench",
            "my": "Consultation workbench"
        ],
        "coach.consult.untitled": [
            "zh-CN": "咨询",
            "en": "Consultation",
            "th": "Consultation",
            "vi": "Consultation",
            "id": "Consultation",
            "ms": "Consultation",
            "fil": "Consultation",
            "km": "Consultation",
            "lo": "Consultation",
            "my": "Consultation"
        ],
        "coach.consult.empty": [
            "zh-CN": "这个分组还没有咨询",
            "en": "No consultations in this group",
            "th": "No consultations in this group",
            "vi": "No consultations in this group",
            "id": "No consultations in this group",
            "ms": "No consultations in this group",
            "fil": "No consultations in this group",
            "km": "No consultations in this group",
            "lo": "No consultations in this group",
            "my": "No consultations in this group"
        ],
        "coach.consult.filter.open": [
            "zh-CN": "待接",
            "en": "Pending",
            "th": "Pending",
            "vi": "Pending",
            "id": "Pending",
            "ms": "Pending",
            "fil": "Pending",
            "km": "Pending",
            "lo": "Pending",
            "my": "Pending"
        ],
        "coach.consult.filter.active": [
            "zh-CN": "进行中",
            "en": "Active",
            "th": "Active",
            "vi": "Active",
            "id": "Active",
            "ms": "Active",
            "fil": "Active",
            "km": "Active",
            "lo": "Active",
            "my": "Active"
        ],
        "coach.consult.filter.closed": [
            "zh-CN": "已结束",
            "en": "Closed",
            "th": "Closed",
            "vi": "Closed",
            "id": "Closed",
            "ms": "Closed",
            "fil": "Closed",
            "km": "Closed",
            "lo": "Closed",
            "my": "Closed"
        ],
        "coach.consult.status.open": [
            "zh-CN": "待接",
            "en": "Pending",
            "th": "Pending",
            "vi": "Pending",
            "id": "Pending",
            "ms": "Pending",
            "fil": "Pending",
            "km": "Pending",
            "lo": "Pending",
            "my": "Pending"
        ],
        "coach.consult.status.pending": [
            "zh-CN": "待回复",
            "en": "Awaiting reply",
            "th": "Awaiting reply",
            "vi": "Awaiting reply",
            "id": "Awaiting reply",
            "ms": "Awaiting reply",
            "fil": "Awaiting reply",
            "km": "Awaiting reply",
            "lo": "Awaiting reply",
            "my": "Awaiting reply"
        ],
        "coach.consult.status.replied": [
            "zh-CN": "已回复",
            "en": "Replied",
            "th": "Replied",
            "vi": "Replied",
            "id": "Replied",
            "ms": "Replied",
            "fil": "Replied",
            "km": "Replied",
            "lo": "Replied",
            "my": "Replied"
        ],
        "coach.consult.status.inProgress": [
            "zh-CN": "处理中",
            "en": "In progress",
            "th": "In progress",
            "vi": "In progress",
            "id": "In progress",
            "ms": "In progress",
            "fil": "In progress",
            "km": "In progress",
            "lo": "In progress",
            "my": "In progress"
        ],
        "coach.consult.status.closed": [
            "zh-CN": "已结束",
            "en": "Closed",
            "th": "Closed",
            "vi": "Closed",
            "id": "Closed",
            "ms": "Closed",
            "fil": "Closed",
            "km": "Closed",
            "lo": "Closed",
            "my": "Closed"
        ],
        "coach.consult.status.cancelled": [
            "zh-CN": "已取消",
            "en": "Cancelled",
            "th": "Cancelled",
            "vi": "Cancelled",
            "id": "Cancelled",
            "ms": "Cancelled",
            "fil": "Cancelled",
            "km": "Cancelled",
            "lo": "Cancelled",
            "my": "Cancelled"
        ],
        "coach.esc.eyebrow": [
            "zh-CN": "ESCALATIONS",
            "en": "ESCALATIONS",
            "th": "ESCALATIONS",
            "vi": "ESCALATIONS",
            "id": "ESCALATIONS",
            "ms": "ESCALATIONS",
            "fil": "ESCALATIONS",
            "km": "ESCALATIONS",
            "lo": "ESCALATIONS",
            "my": "ESCALATIONS"
        ],
        "coach.esc.title": [
            "zh-CN": "升级工单",
            "en": "Escalated tickets",
            "th": "Escalated tickets",
            "vi": "Escalated tickets",
            "id": "Escalated tickets",
            "ms": "Escalated tickets",
            "fil": "Escalated tickets",
            "km": "Escalated tickets",
            "lo": "Escalated tickets",
            "my": "Escalated tickets"
        ],
        "coach.esc.empty": [
            "zh-CN": "暂无工单",
            "en": "No tickets",
            "th": "No tickets",
            "vi": "No tickets",
            "id": "No tickets",
            "ms": "No tickets",
            "fil": "No tickets",
            "km": "No tickets",
            "lo": "No tickets",
            "my": "No tickets"
        ],
        "coach.esc.contact": [
            "zh-CN": "联系电话",
            "en": "Contact",
            "th": "Contact",
            "vi": "Contact",
            "id": "Contact",
            "ms": "Contact",
            "fil": "Contact",
            "km": "Contact",
            "lo": "Contact",
            "my": "Contact"
        ],
        "coach.esc.existingNote": [
            "zh-CN": "处理备注",
            "en": "Note",
            "th": "Note",
            "vi": "Note",
            "id": "Note",
            "ms": "Note",
            "fil": "Note",
            "km": "Note",
            "lo": "Note",
            "my": "Note"
        ],
        "coach.esc.claim": [
            "zh-CN": "认领工单",
            "en": "Claim",
            "th": "Claim",
            "vi": "Claim",
            "id": "Claim",
            "ms": "Claim",
            "fil": "Claim",
            "km": "Claim",
            "lo": "Claim",
            "my": "Claim"
        ],
        "coach.esc.claimed": [
            "zh-CN": "已认领该工单",
            "en": "Ticket claimed",
            "th": "Ticket claimed",
            "vi": "Ticket claimed",
            "id": "Ticket claimed",
            "ms": "Ticket claimed",
            "fil": "Ticket claimed",
            "km": "Ticket claimed",
            "lo": "Ticket claimed",
            "my": "Ticket claimed"
        ],
        "coach.esc.note.title": [
            "zh-CN": "填写处理备注",
            "en": "Add a closing note",
            "th": "Add a closing note",
            "vi": "Add a closing note",
            "id": "Add a closing note",
            "ms": "Add a closing note",
            "fil": "Add a closing note",
            "km": "Add a closing note",
            "lo": "Add a closing note",
            "my": "Add a closing note"
        ],
        "coach.esc.note.placeholder": [
            "zh-CN": "记录处理结论，便于后续追溯",
            "en": "Record the resolution for future reference",
            "th": "Record the resolution for future reference",
            "vi": "Record the resolution for future reference",
            "id": "Record the resolution for future reference",
            "ms": "Record the resolution for future reference",
            "fil": "Record the resolution for future reference",
            "km": "Record the resolution for future reference",
            "lo": "Record the resolution for future reference",
            "my": "Record the resolution for future reference"
        ],
        "coach.esc.note.message": [
            "zh-CN": "保存备注并关闭工单；关闭后该工单不再计入待处理。",
            "en": "The note is saved and the ticket closed; it no longer counts as pending.",
            "th": "The note is saved and the ticket closed; it no longer counts as pending.",
            "vi": "The note is saved and the ticket closed; it no longer counts as pending.",
            "id": "The note is saved and the ticket closed; it no longer counts as pending.",
            "ms": "The note is saved and the ticket closed; it no longer counts as pending.",
            "fil": "The note is saved and the ticket closed; it no longer counts as pending.",
            "km": "The note is saved and the ticket closed; it no longer counts as pending.",
            "lo": "The note is saved and the ticket closed; it no longer counts as pending.",
            "my": "The note is saved and the ticket closed; it no longer counts as pending."
        ],
        "coach.esc.status.pending": [
            "zh-CN": "待处理",
            "en": "Pending",
            "th": "Pending",
            "vi": "Pending",
            "id": "Pending",
            "ms": "Pending",
            "fil": "Pending",
            "km": "Pending",
            "lo": "Pending",
            "my": "Pending"
        ],
        "coach.esc.status.inProgress": [
            "zh-CN": "处理中",
            "en": "In progress",
            "th": "In progress",
            "vi": "In progress",
            "id": "In progress",
            "ms": "In progress",
            "fil": "In progress",
            "km": "In progress",
            "lo": "In progress",
            "my": "In progress"
        ],
        "coach.esc.status.closed": [
            "zh-CN": "已关闭",
            "en": "Closed",
            "th": "Closed",
            "vi": "Closed",
            "id": "Closed",
            "ms": "Closed",
            "fil": "Closed",
            "km": "Closed",
            "lo": "Closed",
            "my": "Closed"
        ],
        "coach.profile.eyebrow": [
            "zh-CN": "COACH PROFILE",
            "en": "COACH PROFILE",
            "th": "COACH PROFILE",
            "vi": "COACH PROFILE",
            "id": "COACH PROFILE",
            "ms": "COACH PROFILE",
            "fil": "COACH PROFILE",
            "km": "COACH PROFILE",
            "lo": "COACH PROFILE",
            "my": "COACH PROFILE"
        ],
        "coach.profile.title": [
            "zh-CN": "我的资料",
            "en": "My profile",
            "th": "My profile",
            "vi": "My profile",
            "id": "My profile",
            "ms": "My profile",
            "fil": "My profile",
            "km": "My profile",
            "lo": "My profile",
            "my": "My profile"
        ],
        "coach.profile.realName": [
            "zh-CN": "真实姓名",
            "en": "Real name",
            "th": "Real name",
            "vi": "Real name",
            "id": "Real name",
            "ms": "Real name",
            "fil": "Real name",
            "km": "Real name",
            "lo": "Real name",
            "my": "Real name"
        ],
        "coach.profile.realName.hint": [
            "zh-CN": "用于用户看到的康养师署名",
            "en": "Shown to users as your coach name",
            "th": "Shown to users as your coach name",
            "vi": "Shown to users as your coach name",
            "id": "Shown to users as your coach name",
            "ms": "Shown to users as your coach name",
            "fil": "Shown to users as your coach name",
            "km": "Shown to users as your coach name",
            "lo": "Shown to users as your coach name",
            "my": "Shown to users as your coach name"
        ],
        "coach.profile.specialty": [
            "zh-CN": "擅长方向",
            "en": "Specialty",
            "th": "Specialty",
            "vi": "Specialty",
            "id": "Specialty",
            "ms": "Specialty",
            "fil": "Specialty",
            "km": "Specialty",
            "lo": "Specialty",
            "my": "Specialty"
        ],
        "coach.profile.specialty.hint": [
            "zh-CN": "擅长方向，用逗号分隔",
            "en": "Separate specialties with commas",
            "th": "Separate specialties with commas",
            "vi": "Separate specialties with commas",
            "id": "Separate specialties with commas",
            "ms": "Separate specialties with commas",
            "fil": "Separate specialties with commas",
            "km": "Separate specialties with commas",
            "lo": "Separate specialties with commas",
            "my": "Separate specialties with commas"
        ],
        "coach.profile.years": [
            "zh-CN": "从业年限",
            "en": "Years of practice",
            "th": "Years of practice",
            "vi": "Years of practice",
            "id": "Years of practice",
            "ms": "Years of practice",
            "fil": "Years of practice",
            "km": "Years of practice",
            "lo": "Years of practice",
            "my": "Years of practice"
        ],
        "coach.profile.years.hint": [
            "zh-CN": "例如 5",
            "en": "e.g. 5",
            "th": "e.g. 5",
            "vi": "e.g. 5",
            "id": "e.g. 5",
            "ms": "e.g. 5",
            "fil": "e.g. 5",
            "km": "e.g. 5",
            "lo": "e.g. 5",
            "my": "e.g. 5"
        ],
        "coach.profile.phone": [
            "zh-CN": "手机号",
            "en": "Phone",
            "th": "Phone",
            "vi": "Phone",
            "id": "Phone",
            "ms": "Phone",
            "fil": "Phone",
            "km": "Phone",
            "lo": "Phone",
            "my": "Phone"
        ],
        "coach.profile.phone.hint": [
            "zh-CN": "方便平台联系你",
            "en": "So the platform can reach you",
            "th": "So the platform can reach you",
            "vi": "So the platform can reach you",
            "id": "So the platform can reach you",
            "ms": "So the platform can reach you",
            "fil": "So the platform can reach you",
            "km": "So the platform can reach you",
            "lo": "So the platform can reach you",
            "my": "So the platform can reach you"
        ],
        "coach.profile.bio": [
            "zh-CN": "个人简介",
            "en": "Bio",
            "th": "Bio",
            "vi": "Bio",
            "id": "Bio",
            "ms": "Bio",
            "fil": "Bio",
            "km": "Bio",
            "lo": "Bio",
            "my": "Bio"
        ],
        "coach.profile.bio.hint": [
            "zh-CN": "简要介绍你的经验与服务方式",
            "en": "Briefly describe your experience and approach",
            "th": "Briefly describe your experience and approach",
            "vi": "Briefly describe your experience and approach",
            "id": "Briefly describe your experience and approach",
            "ms": "Briefly describe your experience and approach",
            "fil": "Briefly describe your experience and approach",
            "km": "Briefly describe your experience and approach",
            "lo": "Briefly describe your experience and approach",
            "my": "Briefly describe your experience and approach"
        ],
        "coach.profile.save": [
            "zh-CN": "保存资料",
            "en": "Save profile",
            "th": "Save profile",
            "vi": "Save profile",
            "id": "Save profile",
            "ms": "Save profile",
            "fil": "Save profile",
            "km": "Save profile",
            "lo": "Save profile",
            "my": "Save profile"
        ],
        "coach.profile.saving": [
            "zh-CN": "正在保存…",
            "en": "Saving…",
            "th": "Saving…",
            "vi": "Saving…",
            "id": "Saving…",
            "ms": "Saving…",
            "fil": "Saving…",
            "km": "Saving…",
            "lo": "Saving…",
            "my": "Saving…"
        ],
        "coach.profile.saved": [
            "zh-CN": "资料已保存",
            "en": "Profile saved",
            "th": "Profile saved",
            "vi": "Profile saved",
            "id": "Profile saved",
            "ms": "Profile saved",
            "fil": "Profile saved",
            "km": "Profile saved",
            "lo": "Profile saved",
            "my": "Profile saved"
        ],
        "coach.profile.apply": [
            "zh-CN": "提交认证审核",
            "en": "Submit for review",
            "th": "Submit for review",
            "vi": "Submit for review",
            "id": "Submit for review",
            "ms": "Submit for review",
            "fil": "Submit for review",
            "km": "Submit for review",
            "lo": "Submit for review",
            "my": "Submit for review"
        ],
        "coach.profile.applied": [
            "zh-CN": "已提交认证审核，请等待平台处理",
            "en": "Submitted for review. Please wait for the platform.",
            "th": "Submitted for review. Please wait for the platform.",
            "vi": "Submitted for review. Please wait for the platform.",
            "id": "Submitted for review. Please wait for the platform.",
            "ms": "Submitted for review. Please wait for the platform.",
            "fil": "Submitted for review. Please wait for the platform.",
            "km": "Submitted for review. Please wait for the platform.",
            "lo": "Submitted for review. Please wait for the platform.",
            "my": "Submitted for review. Please wait for the platform."
        ],
        "coach.profile.rejectedReason": [
            "zh-CN": "驳回原因",
            "en": "Rejection reason",
            "th": "Rejection reason",
            "vi": "Rejection reason",
            "id": "Rejection reason",
            "ms": "Rejection reason",
            "fil": "Rejection reason",
            "km": "Rejection reason",
            "lo": "Rejection reason",
            "my": "Rejection reason"
        ],
        "coach.profile.needName": [
            "zh-CN": "提交认证前请填写真实姓名",
            "en": "Fill in your real name before submitting",
            "th": "Fill in your real name before submitting",
            "vi": "Fill in your real name before submitting",
            "id": "Fill in your real name before submitting",
            "ms": "Fill in your real name before submitting",
            "fil": "Fill in your real name before submitting",
            "km": "Fill in your real name before submitting",
            "lo": "Fill in your real name before submitting",
            "my": "Fill in your real name before submitting"
        ],
        "coach.profile.needSpecialty": [
            "zh-CN": "提交认证前请填写擅长领域",
            "en": "Fill in your specialty before submitting",
            "th": "Fill in your specialty before submitting",
            "vi": "Fill in your specialty before submitting",
            "id": "Fill in your specialty before submitting",
            "ms": "Fill in your specialty before submitting",
            "fil": "Fill in your specialty before submitting",
            "km": "Fill in your specialty before submitting",
            "lo": "Fill in your specialty before submitting",
            "my": "Fill in your specialty before submitting"
        ],
        "coach.profile.needYears": [
            "zh-CN": "提交认证前请填写从业年限（至少 1 年）",
            "en": "Fill in your years of practice (at least 1)",
            "th": "Fill in your years of practice (at least 1)",
            "vi": "Fill in your years of practice (at least 1)",
            "id": "Fill in your years of practice (at least 1)",
            "ms": "Fill in your years of practice (at least 1)",
            "fil": "Fill in your years of practice (at least 1)",
            "km": "Fill in your years of practice (at least 1)",
            "lo": "Fill in your years of practice (at least 1)",
            "my": "Fill in your years of practice (at least 1)"
        ],
        "coach.profile.needPhone": [
            "zh-CN": "提交认证前请填写手机号",
            "en": "Fill in your phone before submitting",
            "th": "Fill in your phone before submitting",
            "vi": "Fill in your phone before submitting",
            "id": "Fill in your phone before submitting",
            "ms": "Fill in your phone before submitting",
            "fil": "Fill in your phone before submitting",
            "km": "Fill in your phone before submitting",
            "lo": "Fill in your phone before submitting",
            "my": "Fill in your phone before submitting"
        ],
        "coach.profile.needBio": [
            "zh-CN": "提交认证前请填写个人简介",
            "en": "Fill in your bio before submitting",
            "th": "Fill in your bio before submitting",
            "vi": "Fill in your bio before submitting",
            "id": "Fill in your bio before submitting",
            "ms": "Fill in your bio before submitting",
            "fil": "Fill in your bio before submitting",
            "km": "Fill in your bio before submitting",
            "lo": "Fill in your bio before submitting",
            "my": "Fill in your bio before submitting"
        ],
        "coach.eyebrow.login": [
            "zh-CN": "COACH SIGN-IN",
            "en": "COACH SIGN-IN",
            "th": "COACH SIGN-IN",
            "vi": "COACH SIGN-IN",
            "id": "COACH SIGN-IN",
            "ms": "COACH SIGN-IN",
            "fil": "COACH SIGN-IN",
            "km": "COACH SIGN-IN",
            "lo": "COACH SIGN-IN",
            "my": "COACH SIGN-IN"
        ],
        "coach.esc.close": [
            "zh-CN": "关闭工单",
            "en": "Close ticket",
            "th": "Close ticket",
            "vi": "Close ticket",
            "id": "Close ticket",
            "ms": "Close ticket",
            "fil": "Close ticket",
            "km": "Close ticket",
            "lo": "Close ticket",
            "my": "Close ticket"
        ],
    ]
}
