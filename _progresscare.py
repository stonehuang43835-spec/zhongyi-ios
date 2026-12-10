import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()

# fields
s = s.replace(
    '    private String pendingDocType = "exam";',
    '    private String pendingDocType = "exam";\n    private UploadProgressDialog uploadProgress;\n    private int uploadTotal;\n    private int uploadTerminal;\n    private int uploadFailed;\n    private final android.os.Handler progressHandler = new android.os.Handler(android.os.Looper.getMainLooper());',
    1,
)

# onDocumentsPicked add progress
s = s.replace(
    '        uploadDocuments(uris, 0, 0, 0);',
    '        uploadTotal = uris.size();\n        uploadTerminal = 0;\n        uploadFailed = 0;\n        uploadProgress = new UploadProgressDialog(requireContext());\n        uploadProgress.show("正在上传 0/" + uploadTotal);\n        uploadDocuments(uris, 0, 0, 0);',
    1,
)

# upload callback and completion
s = s.replace(
    '''    private void uploadDocuments(List<Uri> uris, int index, int success, int failed) {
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
        DocumentUploader.upload(requireContext(), careMemberId, uris.get(index), pendingDocType, (ok, message) -> {
            if (!isAdded()) return;
            if (!ok) {
                Toast.makeText(requireContext(), "第 " + (index + 1) + " 个失败：" + message, Toast.LENGTH_LONG).show();
            }
            uploadDocuments(uris, index + 1, success + (ok ? 1 : 0), failed + (ok ? 0 : 1));
        });
    }''',
    '''    private void uploadDocuments(List<Uri> uris, int index, int success, int failed) {
        if (!isAdded() || getContext() == null) return;
        if (index >= uris.size()) {
            updateProgress("已上传 " + success + " 个，等待解析…");
            return;
        }
        if (uploadProgress != null) {
            uploadProgress.update("正在上传 " + (index + 1) + "/" + uris.size());
        }
        DocumentUploader.upload(requireContext(), careMemberId, uris.get(index), pendingDocType, (ok, message, documentId) -> {
            if (!isAdded()) return;
            if (ok) {
                pollDocument(documentId);
            } else {
                uploadTerminal++;
                uploadFailed++;
                Toast.makeText(requireContext(), "第 " + (index + 1) + " 个失败：" + message, Toast.LENGTH_LONG).show();
                maybeFinishProgress();
            }
            uploadDocuments(uris, index + 1, success + (ok ? 1 : 0), failed + (ok ? 0 : 1));
        });
    }

    private void pollDocument(String documentId) {
        if (documentId == null || documentId.isEmpty()) {
            uploadTerminal++;
            maybeFinishProgress();
            return;
        }
        ApiClient api = new ApiClient(requireContext());
        api.get("/api/v1/records/documents/" + documentId, new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                if (!isAdded()) return;
                String status = data.optString("status", "");
                String error = data.optString("error", "");
                if ("uploaded".equals(status) || "parsing".equals(status) || status.isEmpty()) {
                    updateProgress("正在解析 " + (uploadTerminal + 1) + "/" + uploadTotal);
                    progressHandler.postDelayed(() -> pollDocument(documentId), 1500);
                    return;
                }
                uploadTerminal++;
                if (!"parsed".equals(status)) {
                    uploadFailed++;
                    if (!error.isEmpty()) {
                        Toast.makeText(requireContext(), "文档解析失败：" + error, Toast.LENGTH_LONG).show();
                    }
                }
                updateProgress("解析完成 " + uploadTerminal + "/" + uploadTotal);
                maybeFinishProgress();
            }
            @Override public void onError(String message) {
                if (!isAdded()) return;
                uploadTerminal++;
                uploadFailed++;
                maybeFinishProgress();
            }
        });
    }

    private void updateProgress(String label) {
        if (uploadProgress != null) uploadProgress.update(label);
    }

    private void maybeFinishProgress() {
        if (uploadTotal > 0 && uploadTerminal >= uploadTotal) {
            if (uploadProgress != null) {
                uploadProgress.update("完成：成功 " + (uploadTotal - uploadFailed) + " 个"
                        + (uploadFailed > 0 ? "，失败 " + uploadFailed + " 个" : ""));
                progressHandler.postDelayed(() -> {
                    if (uploadProgress != null) uploadProgress.dismiss();
                    uploadProgress = null;
                    if (isAdded()) {
                        Toast.makeText(requireContext(),
                                "上传完成：成功 " + (uploadTotal - uploadFailed) + " 个"
                                        + (uploadFailed > 0 ? "，失败 " + uploadFailed + " 个" : ""),
                                Toast.LENGTH_LONG).show();
                    }
                }, 1200);
            }
        }
    }''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('care progress')
