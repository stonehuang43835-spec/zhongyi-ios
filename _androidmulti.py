import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    "import java.text.SimpleDateFormat;",
    "import java.text.SimpleDateFormat;\nimport java.util.List;",
    1,
)
s = s.replace(
    "    private final ActivityResultLauncher<String> documentPicker =\n            registerForActivityResult(new ActivityResultContracts.GetContent(), this::onDocumentPicked);",
    "    private final ActivityResultLauncher<String> documentPicker =\n            registerForActivityResult(new ActivityResultContracts.GetMultipleContents(), this::onDocumentsPicked);",
    1,
)
# Replace onDocumentPicked method with multi version
old = '''    private void onDocumentPicked(Uri uri) {
        if (!isAdded() || getContext() == null) return;
        if (uri == null || careMemberId.isEmpty()) {
            Toast.makeText(requireContext(), "档案尚未加载，请稍后重试", Toast.LENGTH_SHORT).show();
            return;
        }
        Toast.makeText(requireContext(), "正在上传…", Toast.LENGTH_SHORT).show();
        DocumentUploader.upload(requireContext(), careMemberId, uri, (ok, message) -> {
            if (!isAdded()) return;
            if (ok) {
                Toast.makeText(requireContext(), "已上传：" + message + "，后台解析中", Toast.LENGTH_LONG).show();
            } else {
                Toast.makeText(requireContext(), "上传失败：" + message, Toast.LENGTH_LONG).show();
            }
        });
    }'''
new = '''    private void onDocumentsPicked(List<Uri> uris) {
        if (!isAdded() || getContext() == null) return;
        if (uris == null || uris.isEmpty()) return;
        if (careMemberId.isEmpty()) {
            Toast.makeText(requireContext(), "档案尚未加载，请稍后重试", Toast.LENGTH_SHORT).show();
            return;
        }
        uploadDocuments(uris, 0, 0, 0);
    }

    /** 依次上传，避免一次性并发超过后端/网络限制。 */
    private void uploadDocuments(List<Uri> uris, int index, int success, int failed) {
        if (!isAdded() || getContext() == null) return;
        if (index >= uris.size()) {
            Toast.makeText(requireContext(),
                    "上传完成：成功 " + success + " 个，失败 " + failed + " 个",
                    Toast.LENGTH_LONG).show();
            return;
        }
        Toast.makeText(requireContext(),
                "正在上传 " + (index + 1) + "/" + uris.size() + "…",
                Toast.LENGTH_SHORT).show();
        DocumentUploader.upload(requireContext(), careMemberId, uris.get(index), (ok, message) -> {
            if (!isAdded()) return;
            if (!ok) {
                Toast.makeText(requireContext(), "第 " + (index + 1) + " 个失败：" + message, Toast.LENGTH_LONG).show();
            }
            uploadDocuments(uris, index + 1, success + (ok ? 1 : 0), failed + (ok ? 0 : 1));
        });
    }'''
assert old in s
s = s.replace(old, new, 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('android multi select')
