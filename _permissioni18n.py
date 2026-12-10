import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\BaseActivity.java'
s = io.open(p, encoding='utf-8').read()

# Insert language flag before dialog; replace literals with variables.
s = s.replace(
    '''        permissionDialogShownThisProcess = true;
        new AlertDialog.Builder(this)
                .setTitle("授权康养功能权限")
                .setMessage("为了正常使用语音问询、语音解读、拍照上传健康档案、消息提醒和康养手环连接，请允许以下权限：\\n\\n"
                        + "· 麦克风：语音问询/语音解读\\n"
                        + "· 相机：拍摄健康档案\\n"
                        + "· 通知：健康提醒与解析结果\\n"
                        + "· 蓝牙：连接康养手环/戒指")
                .setPositiveButton("开始授权", (dialog, which) -> {
                    prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
                    ActivityCompat.requestPermissions(BaseActivity.this,
                            needed.toArray(new String[0]), REQ_GLOBAL_PERMISSIONS);
                })
                .setNegativeButton("稍后", (dialog, which) -> {
                    prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
                    Toast.makeText(this, "可稍后在系统设置中开启权限", Toast.LENGTH_SHORT).show();
                })
                .setCancelable(false)
                .show();''',
    '''        permissionDialogShownThisProcess = true;
        final boolean zh = new SessionStore(this).language().toLowerCase().startsWith("zh");
        String title = zh ? "授权康养功能权限" : "Allow Care Cloud permissions";
        String message = zh
                ? "为了正常使用语音问询、语音解读、拍照上传健康档案、消息提醒和康养手环连接，请允许以下权限：\\n\\n"
                + "· 麦克风：语音问询/语音解读\\n"
                + "· 相机：拍摄健康档案\\n"
                + "· 通知：健康提醒与解析结果\\n"
                + "· 蓝牙：连接康养手环/戒指"
                : "To use voice questions, voice summaries, camera uploads, reminders and the care band, please allow:\\n\\n"
                + "· Microphone: voice questions/summaries\\n"
                + "· Camera: photograph health records\\n"
                + "· Notifications: reminders and parsing results\\n"
                + "· Bluetooth: connect care band/ring";
        new AlertDialog.Builder(this)
                .setTitle(title)
                .setMessage(message)
                .setPositiveButton(zh ? "开始授权" : "Allow", (dialog, which) -> {
                    prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
                    ActivityCompat.requestPermissions(BaseActivity.this,
                            needed.toArray(new String[0]), REQ_GLOBAL_PERMISSIONS);
                })
                .setNegativeButton(zh ? "稍后" : "Later", (dialog, which) -> {
                    prefs.edit().putBoolean(PERMISSION_PREF, true).apply();
                    Toast.makeText(this, zh ? "可稍后在系统设置中开启权限" : "You can enable permissions later in Settings", Toast.LENGTH_SHORT).show();
                })
                .setCancelable(false)
                .show();''',
    1,
)

s = s.replace(
    '''        if (denied.isEmpty()) {
            Toast.makeText(this, "权限已开启", Toast.LENGTH_SHORT).show();
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle("部分权限未开启")
                .setMessage("语音问询、拍照上传、通知或手环连接可能无法使用。可以到系统设置中随时开启。")
                .setPositiveButton("去设置", (dialog, which) -> {
                    Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:" + getPackageName()));
                    startActivity(intent);
                })
                .setNegativeButton("暂不", null)
                .show();''',
    '''        final boolean zh = new SessionStore(this).language().toLowerCase().startsWith("zh");
        if (denied.isEmpty()) {
            Toast.makeText(this, zh ? "权限已开启" : "Permissions enabled", Toast.LENGTH_SHORT).show();
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle(zh ? "部分权限未开启" : "Some permissions are off")
                .setMessage(zh
                        ? "语音问询、拍照上传、通知或手环连接可能无法使用。可以到系统设置中随时开启。"
                        : "Voice questions, camera uploads, notifications or band connection may not work. You can enable them in Settings.")
                .setPositiveButton(zh ? "去设置" : "Settings", (dialog, which) -> {
                    Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:" + getPackageName()));
                    startActivity(intent);
                })
                .setNegativeButton(zh ? "暂不" : "Not now", null)
                .show();''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('permission i18n')
