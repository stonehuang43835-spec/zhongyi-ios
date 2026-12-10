package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.appcompat.app.AlertDialog;
import androidx.core.content.FileProvider;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/**
 * 我的 → 我的知识库（L1 个人私库 / RAG-Wiki）。
 *
 * <p>资料只属于当前登录账号；可上传 txt/md/pdf/docx 或直接写 Wiki 笔记，
 * 私库检索/问答只读本人资料，不混入公共知识库。</p>
 */
public class PrivateKbActivity extends BaseActivity {
    private final ActivityResultLauncher<String[]> filePicker =
            registerForActivityResult(new ActivityResultContracts.OpenMultipleDocuments(), this::onFilesPicked);
    private final ActivityResultLauncher<String> vaultPicker =
            registerForActivityResult(new ActivityResultContracts.GetContent(), this::onVaultFilePicked);

    private ApiClient api;
    private LinearLayout content;
    private LinearLayout docsBox;
    private LinearLayout wikiBox;
    private LinearLayout vaultBox;
    private EditText searchInput;
    private TextView answerView;
    private JSONArray docs = new JSONArray();
    private int uploadPending;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(24));

        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "PRIVATE KNOWLEDGE"));
        titles.addView(NativeUi.title(this, "我的知识库"));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "这里是你自己的资料空间：上传资料、写 Wiki，问询只读取你的内容。"));
        root.addView(NativeUi.body(this, "私库只按当前账号隔离，其他账号不可见。"));

        LinearLayout actions = NativeUi.row(this);
        MaterialButton upload = NativeUi.primaryButton(this, "上传资料");
        upload.setOnClickListener(v -> filePicker.launch(new String[]{
                "text/*", "application/pdf",
                "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        }));
        actions.addView(upload, new LinearLayout.LayoutParams(0, dp(48), 1f));
        MaterialButton note = NativeUi.ghostButton(this, "写 Wiki");
        LinearLayout.LayoutParams noteLp = new LinearLayout.LayoutParams(0, dp(48), 1f);
        noteLp.leftMargin = dp(8);
        actions.addView(note, noteLp);
        LinearLayout.LayoutParams actionLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionLp.topMargin = dp(12);
        root.addView(actions, actionLp);
        note.setOnClickListener(v -> showNoteDialog());

        MaterialCardView searchCard = NativeUi.card(this);
        LinearLayout searchBody = NativeUi.column(this);
        searchBody.setPadding(dp(16), dp(14), dp(16), dp(14));
        searchBody.addView(NativeUi.sectionTitle(this, "问我的私库"));
        searchBody.addView(NativeUi.body(this, "只检索我的私库，答案带 [P#] 引用。"));
        searchInput = NativeUi.input(this, "输入问题，例如：我的饮食记录里有哪些高盐食物？", false);
        searchBody.addView(searchInput);
        MaterialButton ask = NativeUi.primaryButton(this, "检索并回答");
        LinearLayout.LayoutParams askLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(44));
        askLp.topMargin = dp(8);
        searchBody.addView(ask, askLp);
        answerView = NativeUi.body(this, "");
        answerView.setVisibility(android.view.View.GONE);
        searchBody.addView(answerView);
        searchCard.addView(searchBody);
        LinearLayout.LayoutParams searchLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        searchLp.topMargin = dp(12);
        root.addView(searchCard, searchLp);
        ask.setOnClickListener(v -> askPrivate());

        wikiBox = NativeUi.column(this);
        LinearLayout.LayoutParams wikiLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        wikiLp.topMargin = dp(12);
        root.addView(wikiBox, wikiLp);

        docsBox = NativeUi.column(this);
        LinearLayout.LayoutParams docsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        docsLp.topMargin = dp(4);
        root.addView(docsBox, docsLp);

        MaterialCardView vaultCard = NativeUi.card(this);
        LinearLayout vaultBody = NativeUi.column(this);
        vaultBody.setPadding(dp(16), dp(14), dp(16), dp(14));
        vaultBody.addView(NativeUi.sectionTitle(this, "端到端加密仓（L2）"));
        vaultBody.addView(NativeUi.body(this,
                "病例/检查资料在本机用 AES-256-GCM 加密，服务端只存密文。"));
        vaultBody.addView(NativeUi.body(this, "密钥只在本机 Android Keystore；卸载/清数据后无法恢复。"));
        LinearLayout vaultActions = NativeUi.row(this);
        MaterialButton encryptNote = NativeUi.ghostButton(this, "加密笔记");
        encryptNote.setOnClickListener(v -> showEncryptedNoteDialog());
        MaterialButton encryptFile = NativeUi.ghostButton(this, "加密上传");
        encryptFile.setOnClickListener(v -> vaultPicker.launch("*/*"));
        vaultActions.addView(encryptNote, new LinearLayout.LayoutParams(0, dp(42), 1f));
        LinearLayout.LayoutParams efLp = new LinearLayout.LayoutParams(0, dp(42), 1f);
        efLp.leftMargin = dp(8);
        vaultActions.addView(encryptFile, efLp);
        vaultBody.addView(vaultActions);
        vaultBox = NativeUi.column(this);
        vaultBody.addView(vaultBox);
        vaultCard.addView(vaultBody);
        LinearLayout.LayoutParams vaultLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        vaultLp.topMargin = dp(12);
        root.addView(vaultCard, vaultLp);

        content = root;
        setContentView(NativeUi.scroll(this, root));
        loadAll();
        loadVault();
    }

    private void loadAll() {
        api.get("/api/v1/private-kb/docs?limit=200", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                docs = data.optJSONArray("items");
                if (docs == null) docs = new JSONArray();
                renderDocs();
            }
            @Override public void onError(String message) {
                toast(tr("操作失败，请稍后重试"));
            }
        });
        api.get("/api/v1/private-kb/wiki", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                renderWiki(data);
            }
            @Override public void onError(String message) { }
        });
    }

    private void renderWiki(JSONObject data) {
        if (wikiBox == null) return;
        wikiBox.removeAllViews();
        JSONArray tags = data.optJSONArray("tags");
        if (tags == null || tags.length() == 0) return;
        wikiBox.addView(NativeUi.sectionTitle(this, "RAG-Wiki"));
        LinearLayout chips = NativeUi.row(this);
        int shown = 0;
        for (int i = 0; i < tags.length() && shown < 8; i++) {
            JSONObject tag = tags.optJSONObject(i);
            if (tag == null) continue;
            TextView chip = NativeUi.text(this,
                    tag.optString("name") + " · " + tag.optInt("count"), 10,
                    NativeUi.color(this, R.color.care_purple), true);
            chip.setPadding(dp(10), dp(5), dp(10), dp(5));
            chip.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, R.color.care_lavender), 14));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.rightMargin = dp(6);
            lp.bottomMargin = dp(4);
            chips.addView(chip, lp);
            shown++;
        }
        wikiBox.addView(chips);
    }

    private void renderDocs() {
        if (docsBox == null) return;
        docsBox.removeAllViews();
        docsBox.addView(NativeUi.sectionTitle(this, tr("我的资料") + " · " + docs.length()));
        if (docs.length() == 0) {
            MaterialCardView empty = NativeUi.card(this);
            LinearLayout body = NativeUi.column(this);
            body.setPadding(dp(16), dp(14), dp(16), dp(14));
            body.addView(NativeUi.text(this, "还没有私库资料", 14,
                    NativeUi.color(this, R.color.care_ink), true));
            body.addView(NativeUi.text(this,
                    "上传资料或写 Wiki 后，这里会出现你的知识页。",
                    11, NativeUi.color(this, R.color.care_sub), false));
            empty.addView(body);
            docsBox.addView(empty, cardLp());
            return;
        }
        for (int i = 0; i < docs.length(); i++) {
            JSONObject doc = docs.optJSONObject(i);
            if (doc == null) continue;
            docsBox.addView(docCard(doc), cardLp());
        }
    }

    private View docCard(JSONObject doc) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(12));
        String title = doc.optString("title", tr("我的资料"));
        body.addView(NativeUi.text(this, title, 14,
                NativeUi.color(this, R.color.care_ink), true));
        String meta = doc.optString("doc_type", "wiki")
                + " · " + doc.optInt("chunk_count", 0);
        body.addView(NativeUi.text(this, meta, 9,
                NativeUi.color(this, R.color.care_sub), false));
        String summary = doc.optString("summary", "");
        if (!summary.isEmpty()) {
            body.addView(NativeUi.text(this, summary, 11,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        LinearLayout row = NativeUi.row(this);
        MaterialButton open = NativeUi.ghostButton(this, "查看");
        open.setOnClickListener(v -> openDoc(doc.optString("id")));
        MaterialButton del = NativeUi.ghostButton(this, "删除");
        del.setTextColor(NativeUi.color(this, R.color.care_sos));
        del.setOnClickListener(v -> confirmDelete(doc.optString("id"), title));
        row.addView(open, new LinearLayout.LayoutParams(0, dp(38), 1f));
        LinearLayout.LayoutParams delLp = new LinearLayout.LayoutParams(0, dp(38), 1f);
        delLp.leftMargin = dp(8);
        row.addView(del, delLp);
        LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rowLp.topMargin = dp(8);
        body.addView(row, rowLp);
        card.addView(body);
        return card;
    }

    private void openDoc(String id) {
        if (id == null || id.isEmpty()) return;
        api.get("/api/v1/private-kb/docs/" + id, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject document = data.optJSONObject("document");
                String title = document == null ? tr("我的资料") : document.optString("title", tr("我的资料"));
                String text = data.optString("content", "");
                if (text.length() > 6000) text = text.substring(0, 6000) + "\n…";
                new AlertDialog.Builder(PrivateKbActivity.this)
                        .setTitle(title)
                        .setMessage(text.isEmpty() ? tr("操作失败，请稍后重试") : text)
                        .setPositiveButton("关闭", null)
                        .show();
            }
            @Override public void onError(String message) { fail(message); }
        });
    }

    private void confirmDelete(String id, String title) {
        new AlertDialog.Builder(this)
                .setTitle(tr("删除私库资料"))
                .setMessage(title + " · " + tr("删除后不可恢复"))
                .setNegativeButton(tr("取消"), null)
                .setPositiveButton(tr("删除"), (d, w) -> api.delete(
                        "/api/v1/private-kb/docs/" + id, new ApiClient.JsonCallback() {
                            @Override public void onSuccess(JSONObject data) {
                                toast(tr("操作成功"));
                                loadAll();
                            }
                            @Override public void onError(String message) { fail(message); }
                        }))
                .show();
    }

    private void showNoteDialog() {
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(20), dp(8), dp(20), 0);
        EditText title = NativeUi.input(this, tr("标题"), false);
        EditText tags = NativeUi.input(this, tr("标签（可空）"), false);
        EditText body = NativeUi.input(this, tr("内容"), true);
        body.setMinLines(6);
        box.addView(title);
        box.addView(tags);
        box.addView(body);
        new AlertDialog.Builder(this)
                .setTitle(tr("写一篇私库 Wiki"))
                .setView(box)
                .setNegativeButton(tr("取消"), null)
                .setPositiveButton(tr("保存"), (d, w) -> {
                    String t = title.getText().toString().trim();
                    String c = body.getText().toString().trim();
                    if (t.isEmpty() || c.isEmpty()) {
                        toast("标题和内容不能为空");
                        return;
                    }
                    JSONObject payload = new JSONObject();
                    try {
                        payload.put("title", t);
                        payload.put("content", c);
                        payload.put("doc_type", "wiki");
                        payload.put("tags", splitTags(tags.getText().toString()));
                    } catch (Exception ignored) { }
                    api.post("/api/v1/private-kb/notes", payload, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            toast(tr("操作成功"));
                            loadAll();
                        }
                        @Override public void onError(String message) { fail(message); }
                    });
                })
                .show();
    }

    private JSONArray splitTags(String raw) {
        JSONArray out = new JSONArray();
        for (String part : raw.split("[,，;；\\s]+")) {
            String value = part.trim();
            if (!value.isEmpty()) out.put(value);
        }
        return out;
    }

    private void askPrivate() {
        String query = searchInput.getText().toString().trim();
        if (query.isEmpty()) {
            toast("先输入问题");
            return;
        }
        answerView.setVisibility(android.view.View.VISIBLE);
        answerView.setText(tr("正在检索…"));
        JSONObject payload = new JSONObject();
        try {
            payload.put("query", query);
            payload.put("top_k", 5);
        } catch (Exception ignored) { }
        api.post("/api/v1/private-kb/ask", payload, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                String answer = data.optString("answer", "");
                JSONArray citations = data.optJSONArray("citations");
                if (citations != null && citations.length() > 0) {
                    StringBuilder sb = new StringBuilder(answer);
                    sb.append("\n\n");
                    for (int i = 0; i < citations.length(); i++) {
                        JSONObject c = citations.optJSONObject(i);
                        if (c == null) continue;
                        sb.append("\n[").append(c.optString("citation_id")).append("] ")
                                .append(c.optString("title"));
                        String heading = c.optString("heading");
                        if (!heading.isEmpty()) sb.append(" · ").append(heading);
                    }
                    answer = sb.toString();
                }
                answerView.setText(answer);
            }
            @Override public void onError(String message) {
                answerView.setText(tr("操作失败，请稍后重试"));
            }
        });
    }

    private void onFilesPicked(List<Uri> uris) {
        if (uris == null || uris.isEmpty()) return;
        uploadPending = uris.size();
        final int[] done = {0};
        for (Uri uri : new ArrayList<>(uris)) {
            PrivateKbUploader.upload(this, uri, "", tr("我的资料"), "wiki",
                    (ok, message, docId, duplicate) -> {
                        done[0]++;
                        if (ok) {
                            toast(tr("操作成功"));
                        } else {
                            fail(message);
                        }
                        if (done[0] >= uploadPending) loadAll();
                    });
        }
    }

    private void loadVault() {
        api.get("/api/v1/private-kb/vault/items?limit=100", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                renderVault(items == null ? new JSONArray() : items);
            }
            @Override public void onError(String message) {
                if (vaultBox != null) {
                    vaultBox.removeAllViews();
                    vaultBox.addView(NativeUi.text(PrivateKbActivity.this,
                            tr("操作失败，请稍后重试"), 10,
                            NativeUi.color(PrivateKbActivity.this, R.color.care_sub), false));
                }
            }
        });
    }

    private void renderVault(JSONArray items) {
        if (vaultBox == null) return;
        vaultBox.removeAllViews();
        if (items.length() == 0) {
            vaultBox.addView(NativeUi.text(this, "还没有加密资料", 10,
                    NativeUi.color(this, R.color.care_sub), false));
            return;
        }
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            LinearLayout row = NativeUi.row(this);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(0, dp(8), 0, dp(8));
            LinearLayout texts = NativeUi.column(this);
            texts.addView(NativeUi.text(this, item.optString("title", tr("我的资料")), 12,
                    NativeUi.color(this, R.color.care_ink), true));
            texts.addView(NativeUi.text(this,
                    item.optString("alg", "AES-256-GCM") + " · "
                            + item.optInt("size_bytes", 0) + " B", 9,
                    NativeUi.color(this, R.color.care_sub), false));
            row.addView(texts, new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            MaterialButton open = NativeUi.ghostButton(this, "解密");
            open.setOnClickListener(v -> decryptVaultItem(item.optString("id")));
            row.addView(open, new LinearLayout.LayoutParams(dp(76), dp(38)));
            vaultBox.addView(row);
        }
    }

    private void showEncryptedNoteDialog() {
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(20), dp(8), dp(20), 0);
        EditText title = NativeUi.input(this, tr("标题"), false);
        EditText body = NativeUi.input(this, tr("内容"), true);
        body.setMinLines(5);
        box.addView(title);
        box.addView(body);
        new AlertDialog.Builder(this)
                .setTitle(tr("加密笔记（仅本机可解密）"))
                .setView(box)
                .setNegativeButton(tr("取消"), null)
                .setPositiveButton(tr("保存"), (d, w) -> {
                    String t = title.getText().toString().trim();
                    String c = body.getText().toString().trim();
                    if (t.isEmpty() || c.isEmpty()) {
                        toast("标题和内容不能为空");
                        return;
                    }
                    try {
                        byte[] plain = c.getBytes(StandardCharsets.UTF_8);
                        PrivateVaultCrypto.Payload payload = PrivateVaultCrypto.encrypt(this, plain);
                        uploadVault(t, payload, "encrypted-note.txt", "text/plain", plain.length);
                    } catch (Exception e) {
                        android.util.Log.e("PrivateKb", "encrypt note failed", e);
                        fail(e.getMessage());
                    }
                })
                .show();
    }

    private void onVaultFilePicked(Uri uri) {
        if (uri == null) return;
        try {
            String name = "encrypted-file";
            long size = 0;
            try (Cursor cursor = getContentResolver().query(uri, null, null, null, null)) {
                if (cursor != null && cursor.moveToFirst()) {
                    int nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                    int sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE);
                    if (nameIndex >= 0) name = cursor.getString(nameIndex);
                    if (sizeIndex >= 0) size = cursor.getLong(sizeIndex);
                }
            }
            if (size > 20L * 1024 * 1024) {
                fail("file too large");
                return;
            }
            InputStream in = getContentResolver().openInputStream(uri);
            ByteArrayOutputStream bytes = new ByteArrayOutputStream();
            byte[] buffer = new byte[8192];
            int read;
            while (in != null && (read = in.read(buffer)) != -1) bytes.write(buffer, 0, read);
            if (in != null) in.close();
            byte[] plain = bytes.toByteArray();
            if (plain.length == 0) {
                fail("empty file");
                return;
            }
            PrivateVaultCrypto.Payload payload = PrivateVaultCrypto.encrypt(this, plain);
            uploadVault(name, payload, name, getContentResolver().getType(uri), plain.length);
        } catch (Exception e) {
            android.util.Log.e("PrivateKb", "encrypt file failed", e);
            fail(e.getMessage());
        }
    }

    private void uploadVault(String title, PrivateVaultCrypto.Payload payload,
                             String fileName, String mimeType, int size) {
        JSONObject body = new JSONObject();
        try {
            body.put("title", title);
            body.put("ciphertext", payload.ciphertext);
            body.put("nonce", payload.nonce);
            body.put("file_name", fileName);
            body.put("mime_type", mimeType == null ? "application/octet-stream" : mimeType);
            body.put("size_bytes", size);
            body.put("key_hint", "android-keystore");
        } catch (Exception ignored) { }
        api.post("/api/v1/private-kb/vault/items", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                toast(tr("已加密上传，服务端无法解密"));
                loadVault();
            }
            @Override public void onError(String message) {
                android.util.Log.e("PrivateKb", "vault upload failed: " + message);
                fail(message);
            }
        });
    }

    private void decryptVaultItem(String id) {
        api.get("/api/v1/private-kb/vault/items/" + id, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                try {
                    String title = data.optString("title", tr("加密笔记"));
                    String name = data.optString("file_name", "decrypted.bin");
                    String mime = data.optString("mime_type", "application/octet-stream");
                    byte[] plain = PrivateVaultCrypto.decrypt(PrivateKbActivity.this,
                            data.optString("ciphertext"), data.optString("nonce"));
                    File dir = new File(getCacheDir(), "vault");
                    if (!dir.exists() && !dir.mkdirs()) throw new IllegalStateException("cache dir unavailable");
                    File file = new File(dir, sanitize(name));
                    try (FileOutputStream out = new FileOutputStream(file)) {
                        out.write(plain);
                    }
                    if (looksText(plain)) {
                        String text = new String(plain, StandardCharsets.UTF_8);
                        if (text.length() > 5000) text = text.substring(0, 5000) + "\n…";
                        new AlertDialog.Builder(PrivateKbActivity.this)
                                .setTitle(title + " · " + tr("已在本机解密"))
                                .setMessage(text)
                                .setPositiveButton("关闭", null)
                                .setNeutralButton("分享文件", (d, w) -> shareFile(file, mime))
                                .show();
                    } else {
                        toast(tr("操作成功"));
                        shareFile(file, mime);
                    }
                } catch (Exception e) {
                    android.util.Log.e("PrivateKb", "decrypt failed", e);
                    fail(e.getMessage());
                }
            }
            @Override public void onError(String message) { fail(message); }
        });
    }

    private void shareFile(File file, String mime) {
        try {
            Uri uri = FileProvider.getUriForFile(this,
                    getPackageName() + ".fileprovider", file);
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(uri, mime == null || mime.isEmpty()
                    ? "application/octet-stream" : mime);
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(Intent.createChooser(intent, tr("分享文件")));
        } catch (Exception e) {
            android.util.Log.e("PrivateKb", "open decrypted file failed", e);
            fail(e.getMessage());
        }
    }

    private boolean looksText(byte[] data) {
        int sample = Math.min(data.length, 400);
        for (int i = 0; i < sample; i++) {
            int b = data[i] & 0xff;
            if (b == 0) return false;
            if (b < 9 || (b > 13 && b < 32)) return false;
        }
        return true;
    }

    private String sanitize(String name) {
        String value = name == null ? "decrypted.bin" : name.replaceAll("[^A-Za-z0-9._\\-\\u4e00-\\u9fff]", "_");
        return value.isEmpty() ? "decrypted.bin" : value;
    }

    private String tr(String text) {
        return UiTranslator.tr(this, text);
    }

    private void fail(String detail) {
        android.util.Log.w("PrivateKb", "operation failed: " + detail);
        toast(tr("操作失败，请稍后重试"));
    }

    private void toast(String message) {
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show();
    }

    private int dp(int value) {
        return NativeUi.dp(this, value);
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(10);
        return lp;
    }
}
