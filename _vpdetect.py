import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\YuchengRingActivity.java'
s = io.open(p, encoding='utf-8').read()

# In handleStandardResult: detect Veepoo by advertisement
old = '''        String upperName = name == null ? "" : name.toUpperCase();
        if (name == null || name.isEmpty() || upperName.contains("IZ18")
                || upperName.contains("LZ18") || upperName.contains("VEEPOO")) {
            veepooMacs.add(mac);
        }'''
new = '''        boolean isVpDevice = false;
        try {
            if (veepoo != null && result.getScanRecord() != null) {
                isVpDevice = veepoo.isVPDevice(result.getScanRecord().getBytes());
            }
        } catch (Throwable e) {
            Log.w("YuchengRing", "isVPDevice failed", e);
        }
        String upperName = name == null ? "" : name.toUpperCase();
        if (isVpDevice || name == null || name.isEmpty() || upperName.contains("IZ18")
                || upperName.contains("LZ18") || upperName.contains("VEEPOO")) {
            veepooMacs.add(mac);
        }
        if (isVpDevice) {
            if (name == null || name.isEmpty()) name = "IZ18/Veepoo";
            else name = name + " · Veepoo";
        }'''
assert old in s
s = s.replace(old, new, 1)

# Log connect/notify callbacks
s = s.replace('''            @Override public void connectState(int code, BleGattProfile profile, boolean isOadModel) {
                if (code == Code.REQUEST_SUCCESS) {''','''            @Override public void connectState(int code, BleGattProfile profile, boolean isOadModel) {
                Log.i("YuchengRing", "Veepoo connectState code=" + code + " oad=" + isOadModel);
                if (code == Code.REQUEST_SUCCESS) {''', 1)
s = s.replace('''            @Override public void notifyState(int state) {
                if (state == Code.REQUEST_SUCCESS) {''','''            @Override public void notifyState(int state) {
                Log.i("YuchengRing", "Veepoo notifyState=" + state);
                if (state == Code.REQUEST_SUCCESS) {''', 1)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('veepoo advertisement detect + logs')
