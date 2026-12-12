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
    ]
}
