package com.lingdong.kangyang.voice

import android.media.MediaPlayer
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.widget.TextView
import androidx.lifecycle.lifecycleScope
import io.livekit.android.LiveKit
import io.livekit.android.events.RoomEvent
import io.livekit.android.room.Room
import io.livekit.android.room.track.DataPublishReliability
import io.livekit.android.room.track.RemoteAudioTrack
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

/**
 * LiveKit 真机实时语音页（灰度）：
 * - 从后端 /api/v1/voice/livekit-token 取房间 token
 * - 加入 LiveKit 房间，发布麦克风
 * - 由服务端 Agent 订阅用户音轨，走现有 ASR/Agent/TTS
 * - 订阅 xiaolan-voice 音轨播放
 */
class LiveKitVoiceActivity : BaseActivity() {
    private lateinit var liveKit: LiveKit
    private lateinit var room: Room
    private lateinit var statusView: TextView
    private lateinit var transcriptView: TextView
    private var connected = false
    private val mainHandler = Handler(Looper.getMainLooper())
    private var agentSeen = false
    private var emptyChecks = 0
    private var testQuery = ""
    private var testPlayer: MediaPlayer? = null
    private val agentAudioTracks = mutableListOf<RemoteAudioTrack>()
    private var agentSpeaking = false
    private var localSpeaking = false
    private var bargeInMutedUntil = 0L
    private val presenceCheck = object : Runnable {
        override fun run() {
            if (!connected) return
            try {
                if (room.remoteParticipants.isNotEmpty()) {
                    agentSeen = true
                    emptyChecks = 0
                } else if (agentSeen) {
                    emptyChecks += 1
                    if (emptyChecks >= 2) {
                        statusView.text = "本轮已结束"
                        mainHandler.postDelayed({ finish() }, 1200)
                        return
                    }
                }
            } catch (_: Throwable) {
            }
            mainHandler.postDelayed(this, 1000)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        testQuery = intent?.getStringExtra("test_query") ?: ""
        NativeUi.statusBar(this, true)
        val root = NativeUi.column(this)
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg))
        root.setPadding(NativeUi.dp(this, 20f), NativeUi.dp(this, 24f), NativeUi.dp(this, 20f), NativeUi.dp(this, 24f))
        val close = NativeUi.ghostButton(this, "关闭")
        close.setOnClickListener { finish() }
        val topRow = NativeUi.row(this)
        topRow.addView(close)
        topRow.addView(android.view.View(this),
            android.widget.LinearLayout.LayoutParams(0, 1, 1f))
        VoicePlaybackToggle.attachChanged(topRow, this, NativeUi.color(this, R.color.care_ink),
            java.util.function.Consumer { _ -> })
        root.addView(topRow)
        root.addView(NativeUi.eyebrow(this, "LIVEKIT VOICE"))
        root.addView(NativeUi.title(this, "小安实时语音"))
        statusView = NativeUi.body(this, "正在准备房间…")
        statusView.setPadding(0, NativeUi.dp(this, 10f), 0, NativeUi.dp(this, 14f))
        root.addView(statusView)
        transcriptView = NativeUi.body(this, "")
        transcriptView.textSize = 16f
        transcriptView.setPadding(0, NativeUi.dp(this, 8f), 0, NativeUi.dp(this, 8f))
        root.addView(transcriptView)
        root.addView(NativeUi.body(this, "加入后请直接说话；小安会在房间内回答。"))
        setContentView(NativeUi.scroll(this, root))
        connect()
    }

    private fun connect() {
        lifecycleScope.launch {
            try {
                val session = SessionStore(this@LiveKitVoiceActivity)
                val data = withContext(Dispatchers.IO) { fetchToken(session) }
                val url = data.optString("url")
                val token = data.optString("token")
                if (url.isEmpty() || token.isEmpty()) {
                    statusView.text = "房间 token 获取失败"
                    return@launch
                }
                liveKit = LiveKit
                room = LiveKit.create(appContext = applicationContext)
                room.connect(url, token)
                connected = true
                statusView.text = "已加入房间，正在打开麦克风…"
                room.localParticipant.setMicrophoneEnabled(true)
                statusView.text = getString(R.string.ve_livekit_ready)
                observeRoomEvents()
                mainHandler.postDelayed(presenceCheck, 1200)
                if (testQuery.isNotEmpty()) {
                    mainHandler.postDelayed({ playTestQuery() }, 2200)
                }
                Log.i("LiveKitVoice", "joined room=${data.optString("room")}")
            } catch (e: Throwable) {
                Log.w("LiveKitVoice", "connect failed: " + e.message)
                statusView.text = "实时语音连接失败，请稍后重试"
            }
        }
    }

    /**
     * WebRTC 插话：本地用户开始说话时立即静音小安音轨，并向 Agent 发送 barge_in 数据包；
     * Agent 收到后丢弃当前这轮旧 TTS 音频，直到新的 ASR 结果回来。这样不会只“本地静音”
     * 却让旧回复继续生成、下一句又冒出来。
     */
    private fun observeRoomEvents() {
        lifecycleScope.launch {
            try {
                room.events.events.collect { event: RoomEvent ->
                    when (event) {
                        is RoomEvent.TrackSubscribed -> {
                            val track = event.track
                            if (track is RemoteAudioTrack) {
                                agentAudioTracks.add(track)
                            }
                        }
                        is RoomEvent.TrackUnsubscribed -> {
                            val track = event.track
                            if (track is RemoteAudioTrack) {
                                agentAudioTracks.remove(track)
                            }
                        }
                        is RoomEvent.ActiveSpeakersChanged -> {
                            val me = room.localParticipant.identity
                            localSpeaking = event.speakers.any { it.identity == me }
                            agentSpeaking = event.speakers.any {
                                it.identity.toString().startsWith("xiaolan-voice")
                            }
                            if (localSpeaking && agentSpeaking) triggerBargeIn()
                        }
                        else -> {}
                    }
                }
            } catch (e: Throwable) {
                Log.w("LiveKitVoice", "room events failed: " + e.message)
            }
        }
    }

    private fun triggerBargeIn() {
        val now = System.currentTimeMillis()
        if (now < bargeInMutedUntil) return
        bargeInMutedUntil = now + 1200
        agentAudioTracks.forEach {
            try { it.setVolume(0.0) } catch (_: Throwable) {}
        }
        statusView.text = getString(R.string.ve_bargein_stopped)
        lifecycleScope.launch {
            try {
                room.localParticipant.publishData(
                    "{\"type\":\"barge_in\"}".toByteArray(Charsets.UTF_8),
                    DataPublishReliability.RELIABLE
                )
            } catch (e: Throwable) {
                Log.w("LiveKitVoice", "publish barge_in failed: " + e.message)
            }
        }
        mainHandler.postDelayed({
            if (!localSpeaking) {
                agentAudioTracks.forEach {
                    try { it.setVolume(1.0) } catch (_: Throwable) {}
                }
                statusView.text = getString(R.string.ve_livekit_ready)
            }
        }, 1400)
        Log.i("LiveKitVoice", "barge-in detected, muted agent audio")
    }

    private fun fetchToken(session: SessionStore): JSONObject {
        val url = URL(session.server() + "/api/v1/voice/livekit-token?member_id=" + session.memberId())
        val conn = url.openConnection() as HttpURLConnection
        conn.requestMethod = "GET"
        conn.connectTimeout = 10000
        conn.readTimeout = 20000
        conn.setRequestProperty("Authorization", "Bearer " + session.token())
        val text = conn.inputStream.bufferedReader().use { it.readText() }
        val envelope = JSONObject(text)
        return envelope.optJSONObject("Data") ?: JSONObject()
    }

    private fun playTestQuery() {
        try {
            getAssets().open("voice_tests/" + testQuery).use { input ->
                val file = File(cacheDir, "livekit_test.wav")
                FileOutputStream(file).use { output -> input.copyTo(output) }
                testPlayer?.release()
                testPlayer = MediaPlayer().apply {
                    setDataSource(file.absolutePath)
                    setOnCompletionListener { it.release(); testPlayer = null }
                    prepare()
                    start()
                }
            }
            Log.i("LiveKitVoice", "test query playback $testQuery")
        } catch (e: Throwable) {
            Log.w("LiveKitVoice", "test query failed: " + e.message)
        }
    }

    override fun onPause() {
        // 离开页面立即停麦/离房：LiveKit 不能在没有前台服务时继续监听环境音。
        disconnect()
        super.onPause()
    }

    private fun disconnect() {
        if (!connected) return
        connected = false
        try {
            lifecycleScope.launch {
                try {
                    room.localParticipant.setMicrophoneEnabled(false)
                    room.disconnect()
                } catch (e: Throwable) {
                    Log.w("LiveKitVoice", "disconnect: " + e.message)
                }
            }
        } catch (e: Throwable) {
            Log.w("LiveKitVoice", "disconnect launch: " + e.message)
        }
    }

    override fun onDestroy() {
        mainHandler.removeCallbacksAndMessages(null)
        try { testPlayer?.release() } catch (_: Throwable) {}
        testPlayer = null
        disconnect()
        super.onDestroy()
    }
}
