import io

# 1. Move AI text above dimensions in layout
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\res\layout\fragment_care.xml'
s = io.open(p, encoding='utf-8').read()
ai_block = '''            <TextView android:id="@+id/tvOverviewAi" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="10dp" android:lineSpacingExtra="3dp" android:text="" android:textColor="@color/care_ink" android:textSize="10sp"/>

'''
assert ai_block in s
s = s.replace(ai_block, '', 1)
anchor = '''            <TextView android:id="@+id/tvOverviewDimensions"'''
assert anchor in s
s = s.replace(anchor, ai_block + anchor, 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 2. Start AI immediately and avoid duplicate call
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    '''        if (summary != null) summary.setText("正在分析…");
        ApiClient api = new ApiClient(requireContext());''',
    '''        if (summary != null) summary.setText("正在分析…");
        loadHealthOverviewAi(root, aiText);
        ApiClient api = new ApiClient(requireContext());''',
    1,
)
s = s.replace(
    '''                if (disclaimer != null) disclaimer.setText(data.optString("disclaimer", ""));
                loadHealthOverviewAi(root, aiText);
            }''',
    '''                if (disclaimer != null) disclaimer.setText(data.optString("disclaimer", ""));
            }''',
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 3. Raise API read timeout for AI (45s -> 90s)
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\ApiClient.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace('conn.setReadTimeout(45000);', 'conn.setReadTimeout(90000);', 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

print('mobile ai visible')
