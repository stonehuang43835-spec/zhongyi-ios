import io

# Layout overview card
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\res\layout\fragment_care.xml'
s = io.open(p, encoding='utf-8').read()
anchor = '''        <HorizontalScrollView android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="14dp" android:clipToPadding="false" android:overScrollMode="never" android:scrollbars="none">'''
card = '''        <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="14dp" android:background="@drawable/bg_card" android:orientation="vertical" android:padding="16dp">

            <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:gravity="center_vertical" android:orientation="horizontal">

                <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:orientation="vertical">
                    <TextView android:layout_width="wrap_content" android:layout_height="wrap_content" android:fontFamily="sans-serif-medium" android:text="健康综合概览" android:textColor="@color/care_ink" android:textSize="15sp"/>
                    <TextView android:id="@+id/tvOverviewSummary" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="5dp" android:lineSpacingExtra="3dp" android:text="正在根据档案、体检、文档和日常记录生成概览…" android:textColor="@color/care_sub" android:textSize="10sp"/>
                </LinearLayout>

                <TextView android:id="@+id/btnOverviewRefresh" android:layout_width="wrap_content" android:layout_height="wrap_content" android:layout_marginStart="10dp" android:padding="6dp" android:text="刷新分析" android:textColor="@color/care_purple" android:textSize="10sp"/>
            </LinearLayout>

            <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="10dp" android:gravity="center_vertical" android:orientation="horizontal">
                <TextView android:id="@+id/tvOverviewScore" android:layout_width="wrap_content" android:layout_height="wrap_content" android:text="--" android:textColor="@color/care_purple_deep" android:textSize="30sp" android:fontFamily="sans-serif-medium"/>
                <TextView android:id="@+id/tvOverviewLabel" android:layout_width="wrap_content" android:layout_height="wrap_content" android:layout_marginStart="6dp" android:text="分" android:textColor="@color/care_sub" android:textSize="10sp"/>
            </LinearLayout>

            <TextView android:id="@+id/tvOverviewDimensions" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="8dp" android:lineSpacingExtra="2dp" android:text="" android:textColor="@color/care_ink" android:textSize="10sp"/>

            <TextView android:id="@+id/tvOverviewStrengths" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="10dp" android:lineSpacingExtra="2dp" android:text="" android:textColor="@color/care_green" android:textSize="10sp"/>

            <TextView android:id="@+id/tvOverviewWeaknesses" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="8dp" android:lineSpacingExtra="2dp" android:text="" android:textColor="@color/care_sos" android:textSize="10sp"/>

            <TextView android:id="@+id/tvOverviewRecommendations" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="8dp" android:lineSpacingExtra="2dp" android:text="" android:textColor="@color/care_purple_deep" android:textSize="10sp"/>

            <TextView android:id="@+id/tvOverviewDisclaimer" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="8dp" android:text="" android:textColor="@color/care_muted" android:textSize="8sp"/>
        </LinearLayout>

        <HorizontalScrollView android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="14dp" android:clipToPadding="false" android:overScrollMode="never" android:scrollbars="none">'''
assert anchor in s
s = s.replace(anchor, card, 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# CareFragment overview load
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    '''        view.findViewById(R.id.btnUploadCareDoc).setOnClickListener(v -> showUploadTypeDialog());''',
    '''        view.findViewById(R.id.btnUploadCareDoc).setOnClickListener(v -> showUploadTypeDialog());
        view.findViewById(R.id.btnOverviewRefresh).setOnClickListener(v -> loadHealthOverview(view));''',
    1,
)
# after careMemberId assignment, load overview
s = s.replace(
    '                careMemberId = NativePersonalData.clean(data.optString("member_id", ""));',
    '                careMemberId = NativePersonalData.clean(data.optString("member_id", ""));\n                loadHealthOverview(getView());',
    1,
)
# add method before onDocumentPicked
anchor2 = '    private void showUploadTypeDialog() {'
method = '''    private void loadHealthOverview(View root) {
        if (root == null || careMemberId.isEmpty()) return;
        TextView summary = root.findViewById(R.id.tvOverviewSummary);
        TextView score = root.findViewById(R.id.tvOverviewScore);
        TextView label = root.findViewById(R.id.tvOverviewLabel);
        TextView dimensions = root.findViewById(R.id.tvOverviewDimensions);
        TextView strengths = root.findViewById(R.id.tvOverviewStrengths);
        TextView weaknesses = root.findViewById(R.id.tvOverviewWeaknesses);
        TextView recommendations = root.findViewById(R.id.tvOverviewRecommendations);
        TextView disclaimer = root.findViewById(R.id.tvOverviewDisclaimer);
        if (summary != null) summary.setText("正在分析…");
        ApiClient api = new ApiClient(requireContext());
        api.get("/api/v1/records/members/" + careMemberId + "/health-overview", new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                if (!isAdded() || getView() == null) return;
                if (score != null) score.setText(String.valueOf(data.optInt("score", 0)));
                if (label != null) label.setText(data.optString("label", "分"));
                if (summary != null) summary.setText(data.optString("summary", "暂无概览"));
                StringBuilder dims = new StringBuilder();
                org.json.JSONArray dimensionArray = data.optJSONArray("dimensions");
                if (dimensionArray != null) {
                    for (int i = 0; i < dimensionArray.length(); i++) {
                        org.json.JSONObject item = dimensionArray.optJSONObject(i);
                        if (item == null) continue;
                        if (dims.length() > 0) dims.append("\\n");
                        dims.append(item.optString("label", "维度")).append("：")
                                .append(item.optInt("score", 0)).append(" · ")
                                .append(item.optString("detail", ""));
                    }
                }
                if (dimensions != null) dimensions.setText(dims.toString());
                if (strengths != null) strengths.setText("优势\\n" + joinArray(data.optJSONArray("strengths"), "\\n"));
                if (weaknesses != null) weaknesses.setText("短板 / 风险\\n" + joinArray(data.optJSONArray("weaknesses"), "\\n"));
                if (recommendations != null) recommendations.setText("康养建议\\n" + joinArray(data.optJSONArray("recommendations"), "\\n"));
                if (disclaimer != null) disclaimer.setText(data.optString("disclaimer", ""));
            }
            @Override public void onError(String message) {
                if (summary != null) summary.setText("概览加载失败：" + message);
            }
        });
    }

    private static String joinArray(org.json.JSONArray array, String separator) {
        if (array == null) return "";
        StringBuilder builder = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            if (builder.length() > 0) builder.append(separator);
            builder.append("· ").append(array.optString(i, ""));
        }
        return builder.toString();
    }

    private void showUploadTypeDialog() {'''
assert anchor2 in s
s = s.replace(anchor2, method, 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('android overview')
