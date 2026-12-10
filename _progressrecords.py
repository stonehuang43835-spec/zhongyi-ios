import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\RecordsCenterActivity.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    '    private boolean uploading = false;',
    '    private boolean uploading = false;\n    private UploadProgressDialog uploadProgressDialog;\n    private int uploadTotalCount = 0;\n    private int uploadDoneCount = 0;\n    private int uploadFailCount = 0;',
    1,
)

s = s.replace(
    '''        uploading = true;
        renderMemberDetail();
        uploadNextDocument(uris, 0, 0, 0);''',
    '''        uploading = true;
        renderMemberDetail();
        uploadTotalCount = uris.size();
        uploadDoneCount = 0;
        uploadFailCount = 0;
        uploadProgressDialog = new UploadProgressDialog(this);
        uploadProgressDialog.show("正在上传 0/" + uploadTotalCount);
        uploadNextDocument(uris, 0, 0, 0);''',
    1,
)

s = s.replace(
    '''        if (index >= uris.size()) {
            uploading = false;
            NativeUi.toast(this, "上传完成：成功 " + success + " 个，失败 " + failed + " 个");
            renderMemberDetail();
            return;
        }''',
    '''        if (index >= uris.size()) {
            uploading = false;
            if (uploadProgressDialog != null) {
                uploadProgressDialog.update("已提交 " + success + " 个，后台解析中…");
            }
            NativeUi.toast(this, "上传完成：成功 " + success + " 个，失败 " + failed + " 个");
            if (uploadProgressDialog != null) {
                final UploadProgressDialog dialog = uploadProgressDialog;
                uiHandler.postDelayed(() -> {
                    dialog.dismiss();
                    if (uploadProgressDialog == dialog) uploadProgressDialog = null;
                }, 1500);
            }
            renderMemberDetail();
            return;
        }''',
    1,
)

s = s.replace(
    '        DocumentUploader.upload(this, selectedMemberId, uris.get(index), pendingDocType, (ok, message) -> {',
    '        DocumentUploader.upload(this, selectedMemberId, uris.get(index), pendingDocType, (ok, message, documentId) -> {',
    1,
)

s = s.replace(
    '''            uploadNextDocument(uris, current + 1, okCount + (ok ? 1 : 0), failCount + (ok ? 0 : 1));''',
    '''            uploadDoneCount = current + 1;
            if (!ok) uploadFailCount++;
            if (uploadProgressDialog != null) {
                uploadProgressDialog.update("正在上传 " + uploadDoneCount + "/" + uploadTotalCount
                        + (uploadFailCount > 0 ? "，失败 " + uploadFailCount : ""));
            }
            uploadNextDocument(uris, current + 1, okCount + (ok ? 1 : 0), failCount + (ok ? 0 : 1));''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('records progress')
