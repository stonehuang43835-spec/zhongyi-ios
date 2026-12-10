import io

# 1. DocumentUploader docType parameter
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\DocumentUploader.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    'public static void upload(Context context, String memberId, Uri uri, Callback callback) {',
    'public static void upload(Context context, String memberId, Uri uri, Callback callback) {\n        upload(context, memberId, uri, "exam", callback);\n    }\n\n    public static void upload(Context context, String memberId, Uri uri, String docType, Callback callback) {',
    1,
)
s = s.replace(
    '.append("exam\\r\\n")',
    '.append((docType == null || docType.trim().isEmpty() ? "exam" : docType.trim()) + "\\r\\n")',
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 2. CareFragment type dialog and pass docType
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    '    private String careMemberId = "";',
    '    private String careMemberId = "";\n    private String pendingDocType = "exam";',
    1,
)
s = s.replace(
    '''        view.findViewById(R.id.btnUploadCareDoc).setOnClickListener(v -> {
            try {
                documentPicker.launch("*/*");
            } catch (Exception e) {
                Toast.makeText(requireContext(), "无法打开文件选择器", Toast.LENGTH_SHORT).show();
            }
        });''',
    '''        view.findViewById(R.id.btnUploadCareDoc).setOnClickListener(v -> showUploadTypeDialog());''',
    1,
)
s = s.replace(
    '        DocumentUploader.upload(requireContext(), careMemberId, uris.get(index), (ok, message) -> {',
    '        DocumentUploader.upload(requireContext(), careMemberId, uris.get(index), pendingDocType, (ok, message) -> {',
    1,
)
# Add dialog method before onDocumentsPicked
old = '    private void onDocumentsPicked(List<Uri> uris) {'
new = '''    private void showUploadTypeDialog() {
        final String[] labels = {"体检报告", "检查报告", "就诊记录", "用药记录", "其他"};
        final String[] types = {"exam", "report", "record", "medication", "other"};
        new androidx.appcompat.app.AlertDialog.Builder(requireContext())
                .setTitle("选择文档类型")
                .setItems(labels, (dialog, which) -> {
                    pendingDocType = types[which];
                    try {
                        documentPicker.launch("*/*");
                    } catch (Exception e) {
                        Toast.makeText(requireContext(), "无法打开文件选择器", Toast.LENGTH_SHORT).show();
                    }
                })
                .setNegativeButton(android.R.string.cancel, null)
                .show();
    }

    private void onDocumentsPicked(List<Uri> uris) {'''
assert old in s
s = s.replace(old, new, 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 3. RecordsCenter bottom upload button
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\RecordsCenterActivity.java'
s = io.open(p, encoding='utf-8').read()
old = '''        contentHost.addView(buildDocumentsCard(), cardLp());

        MaterialButton back = NativeUi.ghostButton(this, "返回家庭列表");'''
new = '''        contentHost.addView(buildDocumentsCard(), cardLp());

        MaterialButton uploadArchive = NativeUi.primaryButton(this, "上传健康档案");
        uploadArchive.setOnClickListener(v -> showDocTypeDialog());
        contentHost.addView(uploadArchive, cardLp());

        MaterialButton back = NativeUi.ghostButton(this, "返回家庭列表");'''
assert old in s
s = s.replace(old, new, 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

print('mobile upload dialog/button')
