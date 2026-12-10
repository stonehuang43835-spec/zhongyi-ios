import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\RecordsCenterActivity.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    '''    private void launchDocumentPicker() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        try {
            startActivityForResult(intent, REQ_DOCUMENT);
        } catch (Exception e) {
            NativeUi.toast(this, "没有找到可用的文件选择器");
        }
    }''',
    '''    private void launchDocumentPicker() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
        try {
            startActivityForResult(intent, REQ_DOCUMENT);
        } catch (Exception e) {
            NativeUi.toast(this, "没有找到可用的文件选择器");
        }
    }''',
    1,
)

s = s.replace(
    '''    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_DOCUMENT && resultCode == RESULT_OK
                && data != null && data.getData() != null) {
            uploadDocument(data.getData());
        }
    }''',
    '''    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != REQ_DOCUMENT || resultCode != RESULT_OK || data == null) return;
        List<Uri> uris = new ArrayList<>();
        if (data.getClipData() != null) {
            for (int i = 0; i < data.getClipData().getItemCount(); i++) {
                Uri uri = data.getClipData().getItemAt(i).getUri();
                if (uri != null) uris.add(uri);
            }
        } else if (data.getData() != null) {
            uris.add(data.getData());
        }
        if (uris.isEmpty()) {
            NativeUi.toast(this, "没有选择文件");
            return;
        }
        uploadDocumentsSequentially(uris);
    }

    /** 家庭成员详情的批量上传：逐个个上传，避免并发。 */
    private void uploadDocumentsSequentially(List<Uri> uris) {
        if (selectedMemberId.isEmpty()) {
            NativeUi.toast(this, "请先选择成员");
            return;
        }
        uploading = true;
        renderMemberDetail();
        uploadNextDocument(uris, 0, 0, 0);
    }

    private void uploadNextDocument(List<Uri> uris, int index, int success, int failed) {
        if (index >= uris.size()) {
            uploading = false;
            NativeUi.toast(this, "上传完成：成功 " + success + " 个，失败 " + failed + " 个");
            renderMemberDetail();
            return;
        }
        final int current = index;
        final int okCount = success;
        final int failCount = failed;
        DocumentUploader.upload(this, selectedMemberId, uris.get(index), pendingDocType, (ok, message) -> {
            if (!isFinishing()) {
                if (ok) {
                    NativeUi.toast(this, "第 " + (current + 1) + " 个已上传，后台解析中");
                } else {
                    NativeUi.toast(this, "第 " + (current + 1) + " 个失败：" + message);
                }
            }
            uploadNextDocument(uris, current + 1, okCount + (ok ? 1 : 0), failCount + (ok ? 0 : 1));
        });
    }''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('records multi upload')
