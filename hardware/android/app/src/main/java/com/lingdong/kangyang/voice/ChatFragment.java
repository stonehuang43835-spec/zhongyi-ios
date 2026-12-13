package com.lingdong.kangyang.voice;

import android.app.Dialog;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.text.TextUtils;
import android.view.KeyEvent;
import android.view.Gravity;
import android.view.LayoutInflater;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.view.ViewGroup;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.appcompat.app.AlertDialog;
import androidx.fragment.app.Fragment;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 问询页：原生输入、SSE 流式回答、服务端 TTS 与 PC 同源会话历史。 */
public class ChatFragment extends Fragment {
    private static final String VOICE_SUFFIX = "\n\n【语音模式】";
    /** 详情页跳转过来时预填并自动发送的问题。 */
    private static String pendingPrompt;
    /** 场景快捷入口要求开新对话：避免旧会话历史覆盖首轮提问。 */
    private static volatile boolean resetRequested;
    private static String pendingArchiveTitle;

    private ChatAdapter adapter;
    private RecyclerView recycler;
    private EditText input;
    private VoiceRobotClient client;
    private ServerTts tts;
    private SessionStore store;
    private String conversationId = "";
    private String memberId = "";
    private int greetingIndex = -1;
    private boolean demographicsLoading;
    private boolean sending;
    private boolean restoring;
    private long lastResumeRefreshAt;
    private boolean resumeRefreshInFlight;
    private String lastStreamText = "";
    private boolean streamRetried;
    private String streamArchiveTitle;
    private final Handler recordPadHandler = new Handler(Looper.getMainLooper());
    private Runnable recordPadRunnable;
    private boolean recordCommand;
    private boolean responseStarted;

    /** 指标详情页设置待发送的 AI 追问问题。 */
    public static void setPendingPrompt(String prompt) {
        setPendingPrompt(prompt, null);
    }

    /** 首页场景入口：开一段新对话并立即发送专业意图，避免旧历史干扰。 */
    public static void startNewConversationWith(String prompt) {
        pendingPrompt = prompt;
        resetRequested = true;
    }

    public static void setPendingPrompt(String prompt, String archiveTitle) {
        pendingArchiveTitle = archiveTitle;
        pendingPrompt = prompt;
    }

    @Nullable
    @Override
    public View onCreateView(@NonNull LayoutInflater inflater, @Nullable ViewGroup container,
                             @Nullable Bundle savedInstanceState) {
        return inflater.inflate(R.layout.fragment_chat, container, false);
    }

    @Override
    public void onViewCreated(@NonNull View view, @Nullable Bundle savedInstanceState) {
        super.onViewCreated(view, savedInstanceState);
        store = new SessionStore(requireContext());
        conversationId = store.conversationId();
        memberId = store.memberId();
        client = new VoiceRobotClient();
        client.setBaseUrl(store.server());
        client.setToken(store.token());
        client.setLanguage(store.language());
        client.setRefreshToken(store.refreshToken());
        // 问询上下文里的血压必须与 App 展示口径一致：有个人校准就带上偏移，
        // 后端只用于 prompt/上下文，不写回原始 metric。
        org.json.JSONObject bpCalibration = new BpCalibrationStore(requireContext()).data();
        if (bpCalibration != null) client.setBpCalibration(bpCalibration);
        client.setTokenRefreshListener(token -> {
            store.save(store.server(), store.email(), token, store.displayName());
            store.saveRefreshToken(client.getRefreshToken());
        });

        LocalTts fallback = new LocalTts();
        fallback.init(requireContext(), null, null);
        tts = new ServerTts(requireContext(), store.server(), store.token(), fallback);

        recycler = view.findViewById(R.id.chatRecycler);
        adapter = new ChatAdapter();
        LinearLayoutManager manager = new LinearLayoutManager(requireContext());
        manager.setStackFromEnd(false);
        recycler.setLayoutManager(manager);
        recycler.setAdapter(adapter);
        adapter.setOnQuoteListener(text -> {
            if (input == null) return;
            input.setText("引用：" + text + "\n");
            input.requestFocus();
            input.setSelection(input.getText().length());
        });
        showGreeting();

        NativeUi.applyImePadding(view);
        activeInstance = this;
        input = view.findViewById(R.id.etChatInput);
        view.findViewById(R.id.btnChatSend).setOnClickListener(v -> send());
        view.findViewById(R.id.btnChatMic).setOnClickListener(v -> {
            // task-58：无语音识别服务时兜底「改用文字提问」并聚焦输入框。
            if (!VoiceFallback.isRecognitionAvailable(requireContext())) {
                VoiceFallback.showUnavailable(requireActivity(),
                        () -> VoiceFallback.focusInput(requireActivity(), input));
                return;
            }
            startActivity(new Intent(requireContext(), VoiceActivity.class));
        });
        view.findViewById(R.id.btnChatAttach).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), MedicineConsultActivity.class)));
        View chatMenu = view.findViewById(R.id.btnChatMenu);
        if (chatMenu != null) chatMenu.setOnClickListener(v -> showHistory());
        View chatHeader = view.findViewById(R.id.chatHeader);
        if (chatHeader instanceof ViewGroup) {
            VoicePlaybackToggle.attach((ViewGroup) chatHeader, requireContext(),
                    () -> { if (tts != null) tts.stop(); });
        }
        android.widget.TextView chatSub = view.findViewById(R.id.tvChatSub);
        if (chatSub != null) {
            chatSub.setText(UiTranslator.tr(requireContext(),
                    "AI 康养师 · 可随时打断 · 不开药、不诊断"));
        }
        android.widget.TextView boundary = view.findViewById(R.id.tvChatBoundary);
        if (boundary != null) {
            boundary.setText(UiTranslator.tr(requireContext(),
                    "AI 康养师仅作康养参考，不替代医生诊疗；急症请立即拨打 120。"));
            boundary.setOnClickListener(v -> dial120());
        }
        bindScenarioChip(view, R.id.chipDailyStatus, "报告看不懂", "报告看不懂");
        bindScenarioChip(view, R.id.chipBody, "身体不舒服", "身体不舒服");
        bindScenarioChip(view, R.id.chipSleep, "睡不着", "睡不着");
        bindScenarioChip(view, R.id.chipMood, "想找人说说", "想找人说说");
        if (input != null) {
            input.setHint(UiTranslator.tr(requireContext(), "直接说，或打字…"));
        }

        input.setOnEditorActionListener((v, actionId, event) -> {
            if (actionId == EditorInfo.IME_ACTION_SEND
                    || (event != null && event.getKeyCode() == KeyEvent.KEYCODE_ENTER
                    && event.getAction() == KeyEvent.ACTION_DOWN)) {
                send();
                return true;
            }
            return false;
        });

        restoreHistory();
    }

    /** task-58：当前展示中的聊天页实例，供 MainActivity 回到前台时主动聚焦输入框。 */
    private static ChatFragment activeInstance;

    public static void focusActiveInput(android.app.Activity activity) {
        ChatFragment fragment = activeInstance;
        if (fragment == null || fragment.input == null || activity == null) return;
        VoiceFallback.focusInput(activity, fragment.input);
    }

    /** task-58：从语音兜底跳转来时，回到聊天页自动聚焦输入框并弹键盘。 */
    public static boolean requestInputFocus;

    private void showGreeting() {
        String name = store == null ? "康养用户" : store.displayName();
        String salutation = MemberSalutation.of(name,
                store == null ? "" : store.memberGender(),
                store == null ? "" : store.memberBirthDate(),
                store == null ? "zh-CN" : store.language());
        String hello = getString(R.string.chat_welcome, salutation);
        adapter.add(new ChatAdapter.Message(ChatAdapter.TYPE_AI, hello));
        greetingIndex = adapter.getItemCount() - 1;
        loadMemberDemographics();
    }

    /** 读取成员性别/出生日期，把首次问询称呼改成“黄叔叔/张奶奶”等。 */
    private void loadMemberDemographics() {
        if (store == null || memberId == null || memberId.isEmpty()) return;
        if (!store.memberGender().isEmpty() && !store.memberBirthDate().isEmpty()) return;
        if (demographicsLoading) return;
        demographicsLoading = true;
        android.util.Log.i("ChatGreeting", "load demographics member=" + memberId);
        new ApiClient(requireContext()).get("/api/v1/records/members/" + memberId,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(org.json.JSONObject data) {
                        try {
                            // ApiClient.unwrap 已剥掉外层 envelope：回调里通常直接是
                            // {member, family, profile}，兼容旧式 Data 包装。
                            org.json.JSONObject payload = data;
                            if (payload != null && payload.optJSONObject("member") == null
                                    && payload.optJSONObject("Data") != null) {
                                payload = payload.optJSONObject("Data");
                            }
                            org.json.JSONObject member = payload == null ? null : payload.optJSONObject("member");
                            org.json.JSONObject profile = payload == null ? null : payload.optJSONObject("profile");
                            org.json.JSONObject basic = profile == null ? null : profile.optJSONObject("basic_info");
                            String gender = member == null ? "" : member.optString("gender", "");
                            String birth = member == null ? "" : member.optString("birth_date", "");
                            if (gender.isEmpty() && basic != null) gender = basic.optString("gender", "");
                            if (birth.isEmpty() && basic != null) birth = basic.optString("birth_date", "");
                            android.util.Log.i("ChatGreeting", "demographics gender=" + gender + " birth=" + birth);
                            if (store != null) store.saveMemberDemographics(gender, birth);
                            String next = MemberSalutation.of(store == null ? "" : store.displayName(),
                                    gender, birth, store == null ? "zh-CN" : store.language());
                            final String text = getString(R.string.chat_welcome, next);
                            runUiThread(() -> {
                                if (adapter != null && greetingIndex >= 0) {
                                    adapter.updateAt(greetingIndex, text);
                                }
                            });
                        } catch (Exception exc) {
                            android.util.Log.w("ChatGreeting", "demographics parse failed", exc);
                        } finally {
                            demographicsLoading = false;
                        }
                    }

                    @Override public void onError(String message) {
                        android.util.Log.w("ChatGreeting", "demographics request failed: " + message);
                        demographicsLoading = false;
                    }
                });
    }

    /** 模型偶尔在回答开头直呼全名；问询称呼全局统一为“黄叔叔/张奶奶”等。 */
    private String withSalutation(String text) {
        if (text == null || text.isEmpty() || store == null) return text;
        String name = store.displayName();
        if (name == null || name.isEmpty()) return text;
        String salutation = MemberSalutation.of(name, store.memberGender(),
                store.memberBirthDate(), store.language());
        if (salutation == null || salutation.isEmpty() || salutation.equals(name)) return text;
        int limit = Math.min(text.length(), 48);
        String head = text.substring(0, limit);
        if (!head.contains(name)) return text;
        return head.replace(name, salutation) + text.substring(limit);
    }

    private void bindScenarioChip(View root, int chipId, String label, String prompt) {
        View chip = root.findViewById(chipId);
        if (!(chip instanceof android.widget.TextView)) return;
        ((android.widget.TextView) chip).setText(UiTranslator.tr(requireContext(), label));
        chip.setOnClickListener(v -> sendQuick(UiTranslator.tr(requireContext(), prompt)));
    }

    private void dial120() {
        try {
            startActivity(new android.content.Intent(android.content.Intent.ACTION_DIAL,
                    android.net.Uri.parse("tel:120")));
        } catch (Throwable e) {
            android.widget.Toast.makeText(requireContext(),
                    UiTranslator.tr(requireContext(), "无法打开拨号，请直接拨打 120"),
                    android.widget.Toast.LENGTH_LONG).show();
        }
    }

    /** 优先恢复上次会话；本地没有会话 ID 时取 PC 端最新有消息的会话。 */
    private void restoreHistory() {
        if (client == null || adapter == null) return;
        restoring = true;
        // 不优先使用本地旧 ID：ESP/PC 可能已写入更新的会话。
        // 进入问询页先按服务端 updated_at 找最新且有消息的会话，实现续聊。
        client.listConversations(new VoiceRobotClient.ArrayCallback() {
            @Override
            public void onSuccess(JSONArray data) {
                // 后端 total_messages 字段长期为 0，不能拿它判断；逐个读消息。
                restoreFromConversations(data, 0);
            }

            @Override
            public void onError(String message) {
                restoring = false;
                final String error = message;
                runUiThread(() -> handleAuthError(error));
            }
        });
    }

    /** 从 PC 会话列表按顺序找第一条真正有消息的会话。 */
    private void restoreFromConversations(JSONArray data, int index) {
        if (data == null || index >= data.length()) {
            restoring = false;
            return;
        }
        JSONObject item = data.optJSONObject(index);
        String cid = item == null ? "" : item.optString("id", item.optString("conversation_id", ""));
        if (cid.isEmpty()) {
            restoreFromConversations(data, index + 1);
            return;
        }
        client.loadMessages(cid, new VoiceRobotClient.ArrayCallback() {
            @Override
            public void onSuccess(JSONArray messages) {
                if (messages.length() > 0) {
                    conversationId = cid;
                    store.saveConversationId(cid);
                    restoring = false;
                    renderMessages(messages);
                } else {
                    restoreFromConversations(data, index + 1);
                }
            }

            @Override
            public void onError(String message) {
                restoring = false;
                final String error = message;
                runUiThread(() -> handleAuthError(error));
            }
        });
    }

    /** ESP/其他端写入最新会话后，回到前台自动切到最新有消息的会话。 */
    private void refreshLatestConversation() {
        if (client == null || adapter == null || sending || restoring || resumeRefreshInFlight) return;
        resumeRefreshInFlight = true;
        client.listConversations(new VoiceRobotClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray data) {
                resumeRefreshInFlight = false;
                if (data == null || data.length() == 0) return;
                restoreFromConversations(data, 0);
            }
            @Override public void onError(String message) {
                resumeRefreshInFlight = false;
            }
        });
    }

    private void loadConversation(String cid, boolean fallbackToList) {
        if (cid == null || cid.trim().isEmpty()) {
            restoring = false;
            return;
        }
        client.loadMessages(cid.trim(), new VoiceRobotClient.ArrayCallback() {
            @Override
            public void onSuccess(JSONArray data) {
                restoring = false;
                if (data.length() == 0) {
                    if (fallbackToList && conversationId.equals(cid)) {
                        conversationId = "";
                        store.saveConversationId("");
                        restoreHistory();
                    } else {
                        runUiThread(() -> Toast.makeText(requireContext(), getString(R.string.ujt_7bcb94bebc42), Toast.LENGTH_SHORT).show());
                    }
                    return;
                }
                conversationId = cid.trim();
                store.saveConversationId(conversationId);
                renderMessages(data);
            }

            @Override
            public void onError(String message) {
                restoring = false;
                final String error = message;
                runUiThread(() -> handleAuthError(error));
            }
        });
    }

    private void renderMessages(JSONArray data) {
        List<ChatAdapter.Message> messages = new ArrayList<>();
        for (int i = 0; i < data.length(); i++) {
            JSONObject item = data.optJSONObject(i);
            if (item == null) continue;
            String role = item.optString("role", "");
            if (!"user".equals(role) && !"assistant".equals(role)) continue;
            String content = item.optString("content", "");
            if (content.trim().isEmpty()) continue;
            if ("user".equals(role)) {
                int suffix = content.indexOf(VOICE_SUFFIX);
                if (suffix > 0) content = content.substring(0, suffix);
            }
            content = ChatAdapter.sanitizeForDisplay(content);
            if (content == null || content.trim().isEmpty()) continue;
            int type = "user".equals(role) ? ChatAdapter.TYPE_USER : ChatAdapter.TYPE_AI;
            String rawTime = item.optString("created_at", item.optString("updated_at", ""));
            messages.add(new ChatAdapter.Message(type, content.trim(), formatMessageTime(rawTime)));
        }
        runUiThread(() -> {
            if (!isAdded() || getActivity() == null) return;
            adapter.clear();
            if (messages.isEmpty()) {
                showGreeting();
            } else {
                adapter.addAll(messages);
            }
            scrollToBottom();
        });
    }

    private static String formatMessageTime(String raw) {
        if (raw == null || raw.trim().isEmpty()) return "";
        try {
            String normalized = raw.trim().replace(' ', 'T');
            if (normalized.length() > 19) normalized = normalized.substring(0, 19);
            java.time.LocalDateTime utc = java.time.LocalDateTime.parse(normalized);
            java.time.LocalDateTime local = utc.plusHours(8);
            return local.format(java.time.format.DateTimeFormatter.ofPattern("MM-dd HH:mm"));
        } catch (Exception ignored) {
            return raw.length() >= 16 ? raw.substring(5, 16).replace('T', ' ') : raw;
        }
    }

    private void showHistory() {
        if (client == null || !isAdded()) return;
        client.listConversations(new VoiceRobotClient.ArrayCallback() {
            @Override
            public void onSuccess(JSONArray data) {
                runUiThread(() -> {
                    if (isAdded()) showHistoryDrawer(data);
                });
            }

            @Override
            public void onError(String message) {
                runUiThread(() -> {
                    if (isAdded()) Toast.makeText(requireContext(),
                            getString(R.string.ujt_3dab07449161) + message, Toast.LENGTH_SHORT).show();
                    handleAuthError(message);
                });
            }
        });
    }

    /** 豆包式左抽屉：按月份分组历史会话 + 新对话。 */
    private void showHistoryDrawer(JSONArray data) {
        if (!isAdded() || getActivity() == null) return;
        Dialog dialog = new Dialog(requireContext());
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE);
        LinearLayout panel = NativeUi.column(requireContext());
        panel.setPadding(dp(18), dp(22), dp(18), dp(16));
        panel.setBackgroundColor(NativeUi.color(requireContext(), R.color.care_white));

        LinearLayout titleRow = NativeUi.row(requireContext());
        TextView title = NativeUi.title(requireContext(), "对话记录");
        titleRow.addView(title, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView close = NativeUi.text(requireContext(), "×", 26,
                NativeUi.color(requireContext(), R.color.care_muted), false);
        close.setGravity(Gravity.CENTER);
        close.setOnClickListener(v -> dialog.dismiss());
        titleRow.addView(close, new LinearLayout.LayoutParams(dp(40), dp(40)));
        panel.addView(titleRow);

        TextView newChat = NativeUi.primaryButton(requireContext(), "＋ 新对话");
        LinearLayout.LayoutParams newLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(46));
        newLp.topMargin = dp(12);
        newChat.setOnClickListener(v -> {
            startNewChat();
            dialog.dismiss();
        });
        panel.addView(newChat, newLp);

        ScrollView scroll = new ScrollView(requireContext());
        scroll.setFillViewport(true);
        LinearLayout list = NativeUi.column(requireContext());
        list.setPadding(0, dp(10), 0, dp(10));
        scroll.addView(list, new ScrollView.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        panel.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        Map<String, List<JSONObject>> groups = new LinkedHashMap<>();
        if (data != null) {
            for (int i = 0; i < data.length(); i++) {
                JSONObject item = data.optJSONObject(i);
                if (item == null || item.optString("id", "").isEmpty()) continue;
                String month = monthLabel(item.optString("created_at",
                        item.optString("updated_at", "")));
                groups.computeIfAbsent(month, k -> new ArrayList<>()).add(item);
            }
        }
        if (groups.isEmpty()) {
            list.addView(NativeUi.body(requireContext(), "还没有历史对话，点“＋ 新对话”开始。"));
        }
        for (Map.Entry<String, List<JSONObject>> group : groups.entrySet()) {
            TextView month = NativeUi.text(requireContext(), group.getKey(), 11,
                    NativeUi.color(requireContext(), R.color.care_muted), true);
            month.setPadding(dp(4), dp(14), 0, dp(6));
            list.addView(month);
            for (JSONObject item : group.getValue()) {
                list.addView(historyRow(dialog, item));
            }
        }

        dialog.setContentView(panel);
        Window window = dialog.getWindow();
        if (window != null) {
            window.setBackgroundDrawable(new ColorDrawable(Color.TRANSPARENT));
            window.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
            window.addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND);
            WindowManager.LayoutParams lp = window.getAttributes();
            lp.width = (int) (getResources().getDisplayMetrics().widthPixels * 0.86f);
            lp.height = WindowManager.LayoutParams.MATCH_PARENT;
            lp.dimAmount = 0.35f;
            window.setAttributes(lp);
        }
        dialog.show();
    }

    private View historyRow(Dialog dialog, JSONObject item) {
        LinearLayout row = NativeUi.column(requireContext());
        row.setPadding(dp(8), dp(10), dp(8), dp(10));
        String title = item.optString("title", getString(R.string.chat_default_title));
        String at = item.optString("updated_at", item.optString("created_at", ""));
        at = formatMessageTime(at);
        TextView name = NativeUi.text(requireContext(), title, 14,
                NativeUi.color(requireContext(), R.color.care_ink), false);
        name.setMaxLines(2);
        name.setEllipsize(android.text.TextUtils.TruncateAt.END);
        row.addView(name);
        TextView time = NativeUi.text(requireContext(), at, 9,
                NativeUi.color(requireContext(), R.color.care_muted), false);
        time.setPadding(0, dp(3), 0, 0);
        row.addView(time);
        row.setOnClickListener(v -> {
            dialog.dismiss();
            loadConversation(item.optString("id", ""), false);
        });
        // 长按删除这条对话（附图 1 的需求）
        row.setOnLongClickListener(v -> {
            confirmDeleteConversation(dialog, item);
            return true;
        });
        return row;
    }

    /** 长按对话记录 → 确认删除；删除成功后刷新列表，若删的是当前会话则回到新对话。 */
    private void confirmDeleteConversation(Dialog historyDialog, JSONObject item) {
        String cid = item == null ? "" : item.optString("id", "");
        if (cid.isEmpty()) return;
        String title = item.optString("title", getString(R.string.chat_default_title));
        String message = UiTranslator.tr(requireContext(), "删除后不可恢复") + "「" + title + "」";
        new AlertDialog.Builder(requireContext())
                .setTitle(UiTranslator.tr(requireContext(), "删除对话"))
                .setMessage(message)
                .setNegativeButton(UiTranslator.tr(requireContext(), "取消"), null)
                .setPositiveButton(UiTranslator.tr(requireContext(), "删除"), (d, w) ->
                        client.deleteConversation(cid, new VoiceRobotClient.JsonCallback() {
                            @Override public void onSuccess(JSONObject data) {
                                runUiThread(() -> {
                                    Toast.makeText(requireContext(),
                                            UiTranslator.tr(requireContext(), "已删除"),
                                            Toast.LENGTH_SHORT).show();
                                    if (cid.equals(conversationId)) {
                                        conversationId = "";
                                        if (store != null) store.saveConversationId("");
                                        if (adapter != null) {
                                            adapter.clear();
                                            showGreeting();
                                        }
                                    }
                                    historyDialog.dismiss();
                                    showHistory();
                                });
                            }

                            @Override public void onError(String error) {
                                runUiThread(() -> Toast.makeText(requireContext(),
                                        UiTranslator.tr(requireContext(), "删除失败"),
                                        Toast.LENGTH_SHORT).show());
                            }
                        }))
                .show();
    }

    private String monthLabel(String raw) {
        String value = raw == null ? "" : raw.replace("T", " ");
        if (value.length() >= 7) {
            try {
                int month = Integer.parseInt(value.substring(5, 7));
                return value.substring(0, 4) + "年" + month + "月";
            } catch (Exception ignored) {
            }
        }
        return "更早";
    }

    private void startNewChat() {
        conversationId = "";
        restoring = false;
        if (store != null) store.saveConversationId("");
        if (adapter != null) {
            adapter.clear();
            showGreeting();
        }
        if (input != null) input.setText("");
        Toast.makeText(requireContext(), "已新开对话", Toast.LENGTH_SHORT).show();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private void sendQuick(String text) {
        if (TextUtils.isEmpty(text)) return;
        input.setText(text);
        send();
    }

    private void send() {
        if (sending || restoring) return;
        String text = input.getText() == null ? "" : input.getText().toString().trim();
        if (text.isEmpty()) return;
        input.setText("");
        hideKeyboard();
        adapter.add(new ChatAdapter.Message(ChatAdapter.TYPE_USER, text));
        maybeInsertHeartRateChart(text);
        adapter.add(new ChatAdapter.Message(ChatAdapter.TYPE_AI, "", true));
        scrollToBottom();
        sending = true;
        scheduleRecordPad(text);

        lastStreamText = text;
        streamRetried = false;
        streamArchiveTitle = pendingArchiveTitle;
        pendingArchiveTitle = null;
        startStream(text);
    }

    /** §1.4：记录类请求 1.2 秒未开始回答，只补一次“稍等，我正在记录”。 */
    private void scheduleRecordPad(String text) {
        cancelRecordPad();
        String value = text == null ? "" : text.trim();
        boolean hasRecord = value.matches(".*(帮我记录|帮我记|记录一下|记一下|记下|上报|打卡|早餐吃|午餐吃|晚餐吃|吃了|喝了|走了[0-9]+步|睡了[0-9]+小时|血压[0-9]+).*");
        boolean hasQuery = value.matches(".*(多少|多久|怎么样|如何|什么|哪些|吗|有没有|查|看看|报告|分析|原因|为什么|怎么办|建议|注意|适合|能不能|可以吗|正常|几点|日期).*");
        recordCommand = hasRecord && !hasQuery;
        responseStarted = false;
        if (!recordCommand) return;
        recordPadRunnable = () -> {
            if (sending && !responseStarted && tts != null && isAdded()) {
                speakIfAllowed(UiTranslator.tr(requireContext(), "稍等，我正在记录"));
            }
        };
        recordPadHandler.postDelayed(recordPadRunnable, 1200);
    }

    private void cancelRecordPad() {
        if (recordPadRunnable != null) {
            recordPadHandler.removeCallbacks(recordPadRunnable);
            recordPadRunnable = null;
        }
    }

    /** 对话框本地确定性问答：天气与首页同源，日期/时间不被模型改写。 */
    private String localChatAnswer(String text) {
        String value = text == null ? "" : text.trim();
        if (value.isEmpty()) return null;
        if (value.matches(".*(天气|气温|下雨|降雨|冷不冷|热不热|穿什么|穿啥|空气质量|雾霾|污染).*")) {
            try {
                return HomeWeather.voiceSummary(requireContext());
            } catch (Throwable ignored) {
                return null;
            }
        }
        if (value.matches(".*(今天几号|今天日期|现在几点|现在时间|今天星期几|今天周几|几月几号|今天是什么日子).*")) {
            java.time.ZonedDateTime now = java.time.ZonedDateTime.now();
            String lang = store == null ? "zh-CN" : store.language();
            if (lang != null && lang.toLowerCase(java.util.Locale.ROOT).startsWith("zh")) {
                String[] weekdays = {"一", "二", "三", "四", "五", "六", "日"};
                return "今天是 " + now.getYear() + " 年 " + now.getMonthValue() + " 月 "
                        + now.getDayOfMonth() + " 日，星期" + weekdays[now.getDayOfWeek().getValue() - 1]
                        + "，现在是 " + String.format(java.util.Locale.US, "%02d:%02d",
                        now.getHour(), now.getMinute()) + "。";
            }
            return "Today is " + now.format(java.time.format.DateTimeFormatter.ofPattern(
                    "EEEE, MMMM d, yyyy", java.util.Locale.ENGLISH))
                    + ", and it is " + now.format(java.time.format.DateTimeFormatter.ofPattern(
                    "HH:mm", java.util.Locale.ENGLISH)) + " now.";
        }
        return null;
    }

    /** 用户问“历史心率/趋势图”时，在问询里内嵌一张真实数据折线图，而不是只回一句“看不到”。 */
    private void maybeInsertHeartRateChart(String text) {
        if (adapter == null || !isHeartRateChartQuery(text)) return;
        if (memberId == null || memberId.isEmpty()) return;
        final int index = adapter.getItemCount();
        adapter.add(ChatAdapter.Message.chart(
                UiTranslator.tr(requireContext(), "最近心率趋势"),
                UiTranslator.tr(requireContext(), "正在读取最近 7 天心率…")));
        scrollToBottom();
        String path = "/api/v1/members/" + memberId
                + "/wearables/metrics?metric_type=heart_rate&days=7&limit=500";
        new ApiClient(requireContext()).get(path, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (!isAdded() || adapter == null) return;
                HeartRateChart chart = buildHeartRateChart(data);
                if (chart == null) {
                    adapter.updateChart(index, null, null,
                            UiTranslator.tr(requireContext(), "暂无足够的历史心率数据"));
                } else {
                    adapter.updateChart(index, chart.values, chart.labels, chart.note);
                }
                scrollToBottom();
            }

            @Override public void onError(String message) {
                if (!isAdded() || adapter == null) return;
                adapter.updateChart(index, null, null,
                        UiTranslator.tr(requireContext(), "暂无足够的历史心率数据"));
                scrollToBottom();
            }
        });
    }

    private static boolean isHeartRateChartQuery(String text) {
        if (text == null) return false;
        String value = text.toLowerCase(java.util.Locale.ROOT);
        boolean heartRate = value.contains("心率") || value.contains("heart rate");
        boolean chart = value.contains("折线") || value.contains("趋势") || value.contains("曲线")
                || value.contains("历史") || value.contains("chart") || value.contains("trend")
                || value.contains("history") || value.contains("graph");
        return heartRate && chart;
    }

    private static final class HeartRateChart {
        final float[] values;
        final String[] labels;
        final String note;

        HeartRateChart(float[] values, String[] labels, String note) {
            this.values = values;
            this.labels = labels;
            this.note = note;
        }
    }

    /** 近 7 天心率优先按天平均；不足 2 天时回退到最近原始记录，避免刚连设备就显示空图。 */
    private HeartRateChart buildHeartRateChart(JSONObject data) {
        JSONArray items = data == null ? null : data.optJSONArray("items");
        if (items == null || items.length() == 0) return null;
        java.util.TreeMap<String, double[]> byDay = new java.util.TreeMap<>();
        java.util.TreeMap<String, Double> raw = new java.util.TreeMap<>();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            double value = item.optDouble("value", Double.NaN);
            if (Double.isNaN(value)) {
                try {
                    value = Double.parseDouble(item.optString("value_text", ""));
                } catch (Throwable ignored) {
                    continue;
                }
            }
            if (value < 30 || value > 210) continue;
            String at = item.optString("start_at", "");
            String day = at.length() >= 10 ? at.substring(0, 10) : "";
            if (day.isEmpty()) continue;
            double[] agg = byDay.get(day);
            if (agg == null) {
                agg = new double[]{0, 0};
                byDay.put(day, agg);
            }
            agg[0] += value;
            agg[1] += 1;
            raw.put(at, value);
        }
        if (byDay.size() >= 2) {
            java.util.List<String> days = new ArrayList<>(byDay.keySet());
            if (days.size() > 7) days = days.subList(days.size() - 7, days.size());
            float[] values = new float[days.size()];
            String[] labels = new String[days.size()];
            double total = 0;
            for (int i = 0; i < days.size(); i++) {
                String day = days.get(i);
                double[] agg = byDay.get(day);
                double average = agg[1] > 0 ? agg[0] / agg[1] : 0;
                values[i] = (float) average;
                labels[i] = day.length() >= 10 ? day.substring(5) : day;
                total += average;
            }
            int overall = (int) Math.round(total / Math.max(1, values.length));
            String note = String.format(java.util.Locale.CHINA,
                    UiTranslator.tr(requireContext(), "近 7 天平均心率 %1$d bpm · 数据来自智能穿戴设备，仅作趋势参考"),
                    overall);
            return new HeartRateChart(values, labels, note);
        }
        // 刚连接/只有今天数据：取最近 30 个点按时间顺序画折线。
        java.util.List<Float> recentValues = new ArrayList<>();
        java.util.List<String> recentLabels = new ArrayList<>();
        java.util.List<String> keys = new ArrayList<>(raw.keySet());
        int start = Math.max(0, keys.size() - 30);
        for (int i = start; i < keys.size(); i++) {
            String at = keys.get(i);
            recentValues.add(raw.get(at).floatValue());
            recentLabels.add(at.length() >= 16 ? at.substring(11, 16) : "");
        }
        if (recentValues.size() < 3) return null;
        float[] values = new float[recentValues.size()];
        for (int i = 0; i < values.length; i++) values[i] = recentValues.get(i);
        String note = UiTranslator.tr(requireContext(),
                "最近心率记录 · 数据来自智能穿戴设备，仅作趋势参考");
        return new HeartRateChart(values, recentLabels.toArray(new String[0]), note);
    }

    /**
     * 播放「问话回答」的语音。
     *
     * 2026-12-12 规则修正：`VoicePlaybackStore`（语音播报开关）**只控制被动播报**
     * （问候/提醒/资讯，见 `ServerTts.speakPassive`）；问话回答、实时语音属于交互式语音，
     * 必须始终可播。旧实现这里也检查了该开关，导致用户关掉播报后文字问询不再出声，
     * 与「不得因该开关静音语音沟通」的 P0 规则冲突。
     */
    private void speakIfAllowed(String text) {
        if (tts == null || text == null || text.trim().isEmpty()) return;
        tts.speak(text);
    }

    private void startStream(final String text) {
        // 对话框与语音共用同一套前置规则：天气/日期/时间先本地确定性回答，
        // 不交给大模型改写；安全/真实数据/知识库由后端 /voice/turn/text-stream 统一前置。
        String local = localChatAnswer(text);
        if (local != null && !local.isEmpty()) {
            responseStarted = true;
            cancelRecordPad();
            adapter.updateLast(local);
            if (tts != null) speakIfAllowed(local);
            // 本地天气/日期属于一次性查询，不进入对话框历史；只有知识库/LLM 的康养问答由后端落库。
            sending = false;
            scrollToBottom();
            return;
        }
        final StringBuilder answer = new StringBuilder();
        client.streamTurn(text, conversationId, memberId, new VoiceRobotClient.StreamCallback() {
            @Override
            public void onSentence(String sentence) {
                onSentence(sentence, false);
            }

            @Override
            public void onSentence(String sentence, boolean paragraph) {
                responseStarted = true;
                cancelRecordPad();
                if (sentence == null || sentence.isEmpty()) return;
                appendSentence(answer, sentence, paragraph);
                final String spoken = withSalutation(answer.toString());
                runUiThread(() -> {
                    adapter.updateLast(spoken);
                    scrollToBottom();
                });
                speakIfAllowed(withSalutation(sentence));
            }

            @Override
            public void onDone(JSONObject event) {
                responseStarted = true;
                cancelRecordPad();
                String cid = event == null ? "" : event.optString("conversation_id", "");
                if (cid != null && !cid.isEmpty()) {
                    conversationId = cid;
                    store.saveConversationId(cid);
                }
                String fullReply = event == null ? "" : event.optString("reply", "").trim();
                if (!fullReply.isEmpty()) {
                    answer.setLength(0);
                    answer.append(fullReply);
                }
                final String archiveAnswer = withSalutation(answer.toString());
                if (!archiveAnswer.isEmpty()) {
                    HealthArchiveAuto.save(requireContext(), "conversation",
                            "康养问询：" + (lastStreamText.length() > 60 ? lastStreamText.substring(0, 60) : lastStreamText),
                            "问：" + lastStreamText + "\n答：" + archiveAnswer, null,
                            "chat_" + conversationId + "_" + System.currentTimeMillis());
                }
                if (streamArchiveTitle != null && !streamArchiveTitle.isEmpty()
                        && !archiveAnswer.isEmpty()) {
                    HealthArchiveAuto.save(requireContext(), "ai_analysis",
                            "AI解读：" + streamArchiveTitle, archiveAnswer, null, null);
                }
                runUiThread(() -> {
                    sending = false;
                    if (answer.length() == 0) {
                        adapter.updateLast(getString(R.string.chat_no_answer));
                    } else {
                        adapter.updateLast(withSalutation(answer.toString()));
                    }
                    scrollToBottom();
                });
            }

            @Override
            public void onError(String message) {
                cancelRecordPad();
                runUiThread(() -> {
                    if (handleAuthError(message)) return;
                    if (TokenGate.isTokenRequired(message)) {
                        sending = false;
                        adapter.updateLast(getString(R.string.token_required_title));
                        scrollToBottom();
                        if (getActivity() != null) {
                            TokenGate.show(getActivity(), message, () -> startStream(lastStreamText));
                        }
                        return;
                    }
                    if (!streamRetried) {
                        streamRetried = true;
                        // 只有“会话不存在”才清空 conversationId；普通网络错误保留会话，
                        // 否则重试后会新开会话，下一句追问就没有上下文了（2026-12-08）。
                        boolean conversationGone = message != null
                                && (message.contains("会话") || message.contains("conversation"))
                                && (message.contains("不存在") || message.contains("404")
                                || message.contains("Not Found"));
                        if (conversationGone) {
                            conversationId = "";
                            store.saveConversationId("");
                        }
                        adapter.updateLast("连接中断，正在自动重试…");
                        scrollToBottom();
                        // 502/容器重启常在 1 秒内恢复，立即重试容易再次撞上；延迟一次再试。
                        recordPadHandler.postDelayed(() -> {
                            if (!isAdded() || client == null) return;
                            startStream(lastStreamText);
                        }, 1200);
                        return;
                    }
                    sending = false;
                    String text = getString(R.string.chat_connection_issue);
                    adapter.updateLast(text);
                    scrollToBottom();
                    if (recordCommand && tts != null) {
                        recordCommand = false;
                        speakIfAllowed(UiTranslator.tr(requireContext(), "这次没有记录成功，请再说一次"));
                    }
                });
            }
        });
    }

    private static void appendSentence(StringBuilder answer, String sentence, boolean paragraph) {
        if (answer.length() > 0) {
            if (paragraph) {
                answer.append("\n\n");
            } else {
                char last = answer.charAt(answer.length() - 1);
                char first = sentence.charAt(0);
                if (isLatinWordChar(last) && isLatinWordChar(first)) answer.append(' ');
            }
        }
        answer.append(sentence);
    }

    private static boolean isLatinWordChar(char c) {
        return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
    }

    private boolean handleAuthError(String message) {
        if (message == null) return false;
        if (!message.contains("HTTP 401") && !message.contains("请先登录")) return false;
        Toast.makeText(requireContext(), getString(R.string.ujt_6a721b060a53), Toast.LENGTH_LONG).show();
        Intent intent = new Intent(requireContext(), LoginActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_NEW_TASK);
        startActivity(intent);
        if (getActivity() != null) getActivity().finish();
        return true;
    }

    private void runUiThread(Runnable runnable) {
        if (getActivity() != null) getActivity().runOnUiThread(runnable);
    }

    private void scrollToBottom() {
        if (recycler != null && adapter != null && adapter.getItemCount() > 0) {
            recycler.post(() -> recycler.smoothScrollToPosition(adapter.getItemCount() - 1));
        }
    }

    private void hideKeyboard() {
        View focus = requireActivity().getCurrentFocus();
        if (focus == null) return;
        InputMethodManager imm = (InputMethodManager) requireContext().getSystemService(android.content.Context.INPUT_METHOD_SERVICE);
        if (imm != null) imm.hideSoftInputFromWindow(focus.getWindowToken(), 0);
    }

    @Override
    public void onResume() {
        super.onResume();
        if (store != null) {
            String fresh = store.memberId();
            if (fresh != null && !fresh.trim().isEmpty()) memberId = fresh.trim();
        }
        if (requestInputFocus && input != null) {
            // task-58：从语音兜底「改用文字提问」跳转而来：聚焦输入框并弹键盘。
            requestInputFocus = false;
            final EditText focusInput = input;
            focusInput.postDelayed(() -> {
                if (!isAdded()) return;
                VoiceFallback.focusInput(requireActivity(), focusInput);
            }, 200);
        }
        if (resetRequested) {
            resetRequested = false;
            // 场景入口开新对话：清掉旧会话，先展示身份/边界介绍，再发送用户意图。
            conversationId = "";
            restoring = false;
            if (store != null) store.saveConversationId("");
            if (adapter != null) {
                adapter.clear();
                showGreeting();
            }
        }
        if (pendingPrompt == null || pendingPrompt.isEmpty()) {
            long now = SystemClock.elapsedRealtime();
            if (now - lastResumeRefreshAt > 5000) {
                lastResumeRefreshAt = now;
                refreshLatestConversation();
            }
        }
        if (pendingPrompt != null && !pendingPrompt.isEmpty() && input != null) {
            String prompt = pendingPrompt;
            pendingPrompt = null;
            sendQuick(prompt);
        }
    }

    @Override
    public void onDestroyView() {
        cancelRecordPad();
        if (tts != null) {
            tts.shutdown();
            tts = null;
        }
        super.onDestroyView();
    }
}
