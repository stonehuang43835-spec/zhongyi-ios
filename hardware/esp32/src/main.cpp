// 灵动康养云 ESP32-S3 语音卫星（参考实现，未在本仓库编译验证）
#include <Arduino.h>
#include <WiFi.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <Preferences.h>
#include <DFRobotDFPlayerMini.h>
#include "config.h"

Preferences prefs;
HardwareSerial dfSerial(2);
DFRobotDFPlayerMini dfPlayer;
bool dfReady = false;
String cachedBrief;

void playPrompt(int index) {
    if (!dfReady) return;
    dfPlayer.volume(20);
    dfPlayer.play(index);
}
unsigned long lastSync = 0;
const unsigned long SYNC_INTERVAL_MS = 6UL * 3600UL * 1000UL;

String apiUrl(const String &path) { return String(API_BASE) + path; }

bool httpGetJson(const String &path, JsonDocument &doc) {
    HTTPClient http;
    http.begin(apiUrl(path));
    http.addHeader("Authorization", String("Bearer ") + DEVICE_TOKEN);
    http.setTimeout(30000);
    int code = http.GET();
    if (code != 200) {
        Serial.printf("[http] GET %s -> %d\n", path.c_str(), code);
        http.end();
        return false;
    }
    DeserializationError err = deserializeJson(doc, http.getString());
    http.end();
    if (err) {
        Serial.printf("[json] parse error %s\n", err.c_str());
        return false;
    }
    return true;
}

void syncOfflinePack() {
    if (WiFi.status() != WL_CONNECTED) return;
    JsonDocument doc;
    String path = "/api/v1/voice/offline-pack?include_audio=false";
    if (strlen(MEMBER_ID) > 0) path += String("&member_id=") + MEMBER_ID;
    if (!httpGetJson(path, doc)) return;
    JsonObject data = doc["Data"].is<JsonObject>() ? doc["Data"].as<JsonObject>() : doc.as<JsonObject>();
    cachedBrief = data["text"].as<String>();
    prefs.putString("brief", cachedBrief);
    Serial.println("[offline] " + cachedBrief);
}

bool postTurn(const String &text) {
    if (WiFi.status() != WL_CONNECTED) return false;
    HTTPClient http;
    http.begin(apiUrl("/api/v1/voice/turn"));
    http.addHeader("Content-Type", "application/json; charset=utf-8");
    http.addHeader("Authorization", String("Bearer ") + DEVICE_TOKEN);
    http.setTimeout(120000);
    JsonDocument req;
    req["text"] = text;
    req["include_audio"] = false; // ESP32 先只取文本，音频播放见 README
    String body;
    serializeJson(req, body);
    int code = http.POST(body);
    if (code != 200) {
        Serial.printf("[http] turn -> %d\n", code);
        http.end();
        return false;
    }
    JsonDocument resp;
    DeserializationError err = deserializeJson(resp, http.getString());
    http.end();
    if (err) return false;
    JsonObject data = resp["Data"].is<JsonObject>() ? resp["Data"].as<JsonObject>() : resp.as<JsonObject>();
    Serial.println("[agent] " + data["reply"].as<String>());
    String safety = data["clinical_safety"]["level"].as<String>();
    if (safety == "emergency" || safety == "crisis") {
        Serial.println("[SOS] emergency/crisis detected");
    }
    return true;
}

void setup() {
    Serial.begin(115200);
    delay(300);
    prefs.begin("voice", false);
    cachedBrief = prefs.getString("brief", "");
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
    Serial.print("WiFi");
    for (int i = 0; i < 40 && WiFi.status() != WL_CONNECTED; i++) { delay(500); Serial.print("."); }
    Serial.println(WiFi.status() == WL_CONNECTED ? " connected" : " offline");
    if (WiFi.status() == WL_CONNECTED) {
        configTime(8 * 3600, 0, "ntp.aliyun.com", "pool.ntp.org");
        syncOfflinePack();
    } else {
        Serial.println("[offline] " + cachedBrief);
    }
    dfSerial.begin(9600, SERIAL_8N1, DFPLAYER_RX, DFPLAYER_TX);
    dfReady = dfPlayer.begin(dfSerial);
    if (!dfReady) Serial.println("[dfplayer] not found (offline prompts disabled)");
    pinMode(0, INPUT_PULLUP); // BOOT 键：短按固定问句，长按播报离线提醒
    pinMode(4, INPUT_PULLUP); // SOS 键
}

void loop() {
    if (millis() - lastSync > SYNC_INTERVAL_MS) {
        lastSync = millis();
        syncOfflinePack();
    }
    static bool lastDown = false;
    bool down = digitalRead(0) == LOW;
    if (down && !lastDown) {
        unsigned long started = millis();
        while (digitalRead(0) == LOW && millis() - started < 1500) delay(20);
        if (millis() - started >= 1500) {
            playPrompt(2);
            Serial.println("[offline] " + cachedBrief);
        } else {
            playPrompt(1);
            postTurn("我不舒服，请帮我看看");
        }
    }
    lastDown = down;

    static bool sosDown = false;
    bool sos = digitalRead(4) == LOW;
    if (sos && !sosDown) {
        playPrompt(4);
        Serial.println("[SOS] call 120 / family now");
        postTurn("请立即拨打120，我可能需要急救");
    }
    sosDown = sos;
    delay(50);
}
