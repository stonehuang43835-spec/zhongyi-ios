import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\YuchengRingActivity.java'
s = io.open(p, encoding='utf-8').read()

# imports
s = s.replace('import android.widget.Button;', 'import android.widget.Button;\nimport android.widget.EditText;\nimport android.text.InputType;', 1)

# Add manual MAC input after scan button
old = '''        scanButton.setOnClickListener(v -> startScan());
        root.addView(scanButton, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(44)));'''
new = '''        scanButton.setOnClickListener(v -> startScan());
        root.addView(scanButton, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(44)));

        EditText macInput = new EditText(this);
        macInput.setHint("输入 IZ18 MAC，例如 E1:21:8C:AF:A4:5E");
        macInput.setSingleLine(true);
        macInput.setInputType(InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        macInput.setTextSize(11);
        root.addView(macInput, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(44)));
        Button manualConnect = new Button(this);
        manualConnect.setText("按 MAC 连接 IZ18");
        manualConnect.setAllCaps(false);
        manualConnect.setOnClickListener(v -> {
            String mac = macInput.getText().toString().trim().toUpperCase();
            if (mac.isEmpty()) {
                status.setText("请先输入 IZ18 的 MAC");
                return;
            }
            stopStandardScan();
            status.setText("正在按 MAC 连接 " + mac + "…");
            if (veepoo != null) connectVeepoo(mac); else YCBTClient.connectBle(mac, connectResponse);
        });
        root.addView(manualConnect, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(44)));'''
assert old in s
s = s.replace(old, new, 1)

# Button layout two lines, taller
s = s.replace('''        deviceList.addView(button, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(44)));''','''        LinearLayout.LayoutParams buttonLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        buttonLp.topMargin = dp(4);
        buttonLp.bottomMargin = dp(4);
        button.setMinHeight(dp(54));
        button.setPadding(dp(8), dp(4), dp(8), dp(4));
        deviceList.addView(button, buttonLp);''', 1)

# Help hint after status initial
s = s.replace('status.setText(R.string.yc_scan_hint);', 'status.setText(R.string.yc_scan_hint + "\\n若列表中无 IZ18：请先关闭厂商 App/断开其连接，或让戒指离开充电盒重新广播。");', 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('ring manual/mac layout')
