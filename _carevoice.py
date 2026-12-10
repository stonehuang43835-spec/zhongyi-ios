import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    '    private boolean aiOverviewLoading;',
    '    private boolean aiOverviewLoading;\n    private ServerTts overviewTts;\n    private boolean overviewVoicePlaying;\n    private String lastAiInterpretation = "";',
    1,
)

s = s.replace(
    '''        view.findViewById(R.id.btnOverviewRefresh).setOnClickListener(v -> loadHealthOverview(view));''',
    '''        view.findViewById(R.id.btnOverviewRefresh).setOnClickListener(v -> loadHealthOverview(view));
        view.findViewById(R.id.btnOverviewVoice).setOnClickListener(v -> toggleOverviewVoice(view));''',
    1,
)

# Set lastAi when success
s = s.replace(
    '''                String disclaimer = data.optString("disclaimer", "");
                if (!disclaimer.isEmpty()) text.append("\\n").append(disclaimer);
                aiText.setText(text.toString());''',
    '''                String disclaimer = data.optString("disclaimer", "");
                if (!disclaimer.isEmpty()) text.append("\\n").append(disclaimer);
                lastAiInterpretation = text.toString();
                aiText.setText(lastAiInterpretation);''',
    1,
)

# Add voice methods before joinArray
anchor = '    private static String joinArray(org.json.JSONArray array, String separator) {'
methods = '''    private void toggleOverviewVoice(View root) {
        TextView button = root.findViewById(R.id.btnOverviewVoice);
        if (overviewVoicePlaying) {
            if (overviewTts != null) overviewTts.stop();
            overviewVoicePlaying = false;
            if (button != null) button.setText("语音解读");
            return;
        }
        if (lastAiInterpretation == null || lastAiInterpretation.trim().isEmpty()) {
            Toast.makeText(requireContext(), "AI 解读还未生成，请稍候", Toast.LENGTH_SHORT).show();
            return;
        }
        ensureOverviewTts();
        if (overviewTts == null) {
            Toast.makeText(requireContext(), "语音服务不可用", Toast.LENGTH_SHORT).show();
            return;
        }
        String plain = lastAiInterpretation.replace("AI 综合解读", "").trim();
        for (String sentence : splitForSpeech(plain)) {
            if (!sentence.isEmpty()) overviewTts.speak(sentence);
        }
        overviewVoicePlaying = true;
        if (button != null) button.setText("停止解读");
    }

    private void ensureOverviewTts() {
        if (overviewTts != null) return;
        LocalTts local = new LocalTts();
        local.init(requireContext(), null, null);
        SessionStore store = new SessionStore(requireContext());
        overviewTts = new ServerTts(requireContext(), store.server(), store.token(), local);
    }

    private static java.util.List<String> splitForSpeech(String text) {
        java.util.List<String> result = new java.util.ArrayList<>();
        if (text == null) return result;
        String[] parts = text.split("(?<=[。！？!?；;\\n])");
        StringBuilder current = new StringBuilder();
        for (String part : parts) {
            String value = part.trim();
            if (value.isEmpty()) continue;
            if (current.length() + value.length() > 180 && current.length() > 0) {
                result.add(current.toString());
                current.setLength(0);
            }
            current.append(value);
            if (current.length() >= 180) {
                result.add(current.toString());
                current.setLength(0);
            }
        }
        if (current.length() > 0) result.add(current.toString());
        return result;
    }

    private static String joinArray(org.json.JSONArray array, String separator) {'''
assert anchor in s
s = s.replace(anchor, methods, 1)

# Stop on destroy view
s = s.replace(
    '''    @Override
    public void onResume() {''',
    '''    @Override
    public void onDestroyView() {
        if (overviewTts != null) {
            overviewTts.stop();
            overviewTts.shutdown();
            overviewTts = null;
        }
        overviewVoicePlaying = false;
        super.onDestroyView();
    }

    @Override
    public void onResume() {''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('care voice')
