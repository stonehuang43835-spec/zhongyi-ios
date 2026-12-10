package com.lingdong.kangyang.voice

import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.BloodPressureRecord
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.OxygenSaturationRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.lifecycle.lifecycleScope
import com.google.android.material.button.MaterialButton
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit

/**
 * 原生 Health Connect 授权 + 同步页。
 * 用户不需要导出文件；授权后读取最近 7 天数据，写入本程序设备档案。
 * 全部界面使用原生 Android View，不包含 WebView。
 */
class HealthConnectActivity : AppCompatActivity() {
    private lateinit var api: ApiClient
    private lateinit var contentHost: LinearLayout
    private lateinit var statusView: TextView
    private var client: HealthConnectClient? = null
    private var memberId = ""

    private val permissions = setOf(
        HealthPermission.getReadPermission(StepsRecord::class),
        HealthPermission.getReadPermission(SleepSessionRecord::class),
        HealthPermission.getReadPermission(HeartRateRecord::class),
        HealthPermission.getReadPermission(OxygenSaturationRecord::class),
        HealthPermission.getReadPermission(BloodPressureRecord::class),
        HealthPermission.getReadPermission(WeightRecord::class),
        HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class),
        HealthPermission.getReadPermission(DistanceRecord::class),
    )

    private val corePermissions = setOf(
        HealthPermission.getReadPermission(StepsRecord::class),
        HealthPermission.getReadPermission(SleepSessionRecord::class),
        HealthPermission.getReadPermission(HeartRateRecord::class),
        HealthPermission.getReadPermission(WeightRecord::class),
    )

    private val requestCorePermissions =
        registerForActivityResult(PermissionController.createRequestPermissionResultContract()) { granted ->
            if (granted.isEmpty()) {
                statusView.text = "系统没有返回任何权限。可能未安装/未启用 Google Health Connect，或系统未弹出授权页。请点「打开系统健康连接设置」手动授权，或改用文件导入。"
            } else {
                statusView.text = "已授权 ${granted.size} 项基础数据，正在同步…"
                lifecycleScope.launch { syncFromHealthConnect(granted) }
            }
        }

    private val requestPermissions =
        registerForActivityResult(PermissionController.createRequestPermissionResultContract()) { granted ->
            when {
                granted.isEmpty() -> {
                    statusView.text = "没有获得权限。请再次点击授权，并在系统弹窗中选择允许；也可以点下方按钮打开系统健康连接设置。"
                }
                granted.containsAll(permissions) -> {
                    statusView.text = "已获得全部授权，正在读取最近 7 天数据…"
                    lifecycleScope.launch { syncFromHealthConnect(granted) }
                }
                else -> {
                    statusView.text = "已授权 ${granted.size}/${permissions.size} 项，先同步已授权项目；其余可在系统健康连接中补开。"
                    lifecycleScope.launch { syncFromHealthConnect(granted) }
                }
            }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        NativeUi.statusBar(this, true)
        api = ApiClient(this)

        val root = NativeUi.column(this)
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg))
        root.setPadding(dp(18), dp(14), dp(18), 0)
        root.addView(buildHeader())

        contentHost = NativeUi.column(this)
        contentHost.setPadding(0, dp(12), 0, dp(24))
        root.addView(NativeUi.scroll(this, contentHost), LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f
        ))
        setContentView(root)
        renderIntro()
        updateHealthConnectStatus()
        resolveMember()
    }

    private fun dp(value: Int): Int = NativeUi.dp(this, value.toFloat())

    private fun buildHeader(): LinearLayout {
        val header = NativeUi.row(this)
        val back = FrameLayout(this)
        back.background = NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21f)
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
            FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER))
        back.setOnClickListener { finish() }
        header.addView(back, LinearLayout.LayoutParams(dp(42), dp(42)))
        val titles = NativeUi.column(this)
        titles.setPadding(dp(12), 0, 0, 0)
        titles.addView(NativeUi.eyebrow(this, "HEALTH CONNECT"))
        val title = NativeUi.title(this, "自动同步手机健康数据")
        title.setPadding(0, dp(3), 0, 0)
        titles.addView(title)
        header.addView(titles, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        return header
    }

    private fun renderIntro() {
        contentHost.removeAllViews()
        val card = NativeUi.card(this)
        val body = NativeUi.column(this)
        body.setPadding(dp(16), dp(16), dp(16), dp(16))
        body.addView(NativeUi.text(this, "不用找数据线，也不用导出文件", 16f,
            NativeUi.color(this, R.color.care_ink), true))
        val desc = NativeUi.body(this,
            "授权后，本程序会从系统 Health Connect 读取最近 7 天的步数、睡眠、心率、血氧、血压、体重、活动热量和距离，按日期存入当前成员的康养档案，并自动参与问询分析。")
        desc.setPadding(0, dp(8), 0, 0)
        body.addView(desc)
        body.addView(NativeUi.space(this, 12))

        val button = NativeUi.primaryButton(this, "授权并自动同步")
        button.setOnClickListener { startPermissionOrSync() }
        body.addView(button)

        val settings = NativeUi.ghostButton(this, "打开系统健康连接设置")
        val settingsLp = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT
        )
        settingsLp.topMargin = dp(8)
        settings.setLayoutParams(settingsLp)
        settings.setOnClickListener { openHealthConnectSettings() }
        body.addView(settings)

        val core = NativeUi.ghostButton(this, "只授权基础数据（步数/睡眠/心率/体重）")
        val coreLp = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT
        )
        coreLp.topMargin = dp(8)
        core.setLayoutParams(coreLp)
        core.setOnClickListener {
            statusView.text = "正在请求基础健康数据权限…"
            try {
                requestCorePermissions.launch(corePermissions)
            } catch (error: Exception) {
                statusView.text = "无法调用系统授权页：${error.message ?: "请检查 Health Connect"}。可手动打开系统健康连接设置。"
            }
        }
        body.addView(core)

        val fallback = NativeUi.ghostButton(this, "改用文件导入健康数据")
        val fallbackLp = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT
        )
        fallbackLp.topMargin = dp(8)
        fallback.setLayoutParams(fallbackLp)
        fallback.setOnClickListener {
            startActivity(Intent(this, RecordsCenterActivity::class.java))
        }
        body.addView(fallback)

        statusView = NativeUi.body(this, "正在检查 Health Connect…")
        statusView.setPadding(0, dp(10), 0, 0)
        body.addView(statusView)

        val help = NativeUi.body(this,
            "如果手机里的华为运动健康、三星健康、小米运动健康等已同步到 Health Connect，这里会自动读取。不会读取通讯录、位置或照片。")
        help.setPadding(0, dp(12), 0, 0)
        body.addView(help)
        card.addView(body)
        contentHost.addView(card, cardLp())
    }

    private fun cardLp(): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT)

    private fun updateHealthConnectStatus() {
        if (!::statusView.isInitialized) return
        val state = HealthConnectClient.getSdkStatus(this)
        statusView.text = when (state) {
            HealthConnectClient.SDK_AVAILABLE -> "Health Connect 可用，点击上方按钮授权并同步。"
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "系统 Health Connect 需要更新，请先在系统设置中更新「健康连接」。"
            else -> "这台手机暂未安装 Health Connect。Android 14 及以上通常在系统设置中；其他机型可在应用商店安装「健康连接」。"
        }
    }

    private fun openHealthConnectSettings() {
        val candidates = listOf(
            Intent("androidx.health.ACTION_HEALTH_CONNECT_SETTINGS"),
            packageManager.getLaunchIntentForPackage("com.google.android.apps.healthdata"),
            Intent(android.provider.Settings.ACTION_SETTINGS),
        )
        for (intent in candidates) {
            if (intent == null) continue
            try {
                startActivity(intent)
                return
            } catch (ignored: Exception) {
            }
        }
        statusView.text = "无法打开系统健康连接设置。请到手机设置中搜索「健康连接 / Health Connect」，或使用文件导入。"
    }

    private fun startPermissionOrSync() {
        val state = HealthConnectClient.getSdkStatus(this)
        if (state != HealthConnectClient.SDK_AVAILABLE) {
            statusView.text = if (state == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED) {
                "系统 Health Connect 需要更新，请先在系统设置中更新「健康连接」。"
            } else {
                "这台手机暂未安装 Health Connect。Android 14 及以上通常在系统设置中；其他机型可在应用商店安装「健康连接」。"
            }
            return
        }
        if (client == null) client = HealthConnectClient.getOrCreate(this)
        statusView.text = "请在系统弹窗中允许读取健康数据"
        try {
            requestPermissions.launch(permissions)
        } catch (error: Exception) {
            statusView.text = "系统没有可用的授权页：${error.message ?: "请检查 Health Connect"}。可点下方按钮打开设置，或只用基础授权/文件导入。"
        }
    }

    private fun resolveMember() {
        api.get("/api/v1/onboarding/status", object : ApiClient.JsonCallback {
            override fun onSuccess(data: JSONObject) {
                memberId = data.optString("member_id")
                if (memberId.isNotBlank()) return
                api.getArray("/api/v1/records/families", object : ApiClient.ArrayCallback {
                    override fun onSuccess(items: JSONArray) {
                        for (i in 0 until items.length()) {
                            val family = items.optJSONObject(i) ?: continue
                            val id = family.optString("default_member_id")
                            if (id.isNotBlank()) {
                                memberId = id
                                return
                            }
                        }
                    }
                    override fun onError(message: String) { /* 授权后再提示 */ }
                })
            }
            override fun onError(message: String) { /* 授权后再提示 */ }
        })
    }

    private suspend fun syncFromHealthConnect(granted: Set<String>) {
        if (!::statusView.isInitialized) return
        if (memberId.isBlank()) {
            statusView.text = "还没有找到成员档案，请先完成资料完善。"
            return
        }
        try {
            val metrics = readMetrics(granted)
            if (metrics.length() == 0) {
                statusView.text = "没有读取到最近 7 天的健康数据。请确认厂商健康 App 已把数据同步到 Health Connect。"
                return
            }
            statusView.text = "读取到 ${metrics.length()} 条日数据，正在写入档案…"
            ensureDeviceAndSync(metrics)
        } catch (error: Exception) {
            statusView.text = "读取失败：${error.message ?: "请检查 Health Connect 权限"}"
        }
    }

    private fun pressureValue(pressure: Any): Double {
        return (pressure.javaClass.getMethod("getMillimetersOfMercury").invoke(pressure) as? Number)?.toDouble() ?: 0.0
    }

    private suspend fun readMetrics(granted: Set<String>): JSONArray {
        val hc = client ?: HealthConnectClient.getOrCreate(this)
        val end = Instant.now()
        val start = end.minus(7, ChronoUnit.DAYS)
        val range = TimeRangeFilter.between(start, end)
        val result = JSONArray()
        val zone = ZoneId.systemDefault()

        fun dayOf(instant: Instant): String = instant.atZone(zone).toLocalDate().toString()

        val stepsByDay = linkedMapOf<String, Double>()
        if (granted.contains(HealthPermission.getReadPermission(StepsRecord::class))) {
            hc.readRecords(ReadRecordsRequest(StepsRecord::class, range)).records.forEach {
                stepsByDay[dayOf(it.startTime)] = (stepsByDay[dayOf(it.startTime)] ?: 0.0) + it.count
            }
        }
        val sleepByDay = linkedMapOf<String, Double>()
        val sleepStagesByDay = linkedMapOf<String, MutableMap<Int, Long>>()
        if (granted.contains(HealthPermission.getReadPermission(SleepSessionRecord::class))) {
            hc.readRecords(ReadRecordsRequest(SleepSessionRecord::class, range)).records.forEach {
                val minutes = java.time.Duration.between(it.startTime, it.endTime).toMinutes().toDouble()
                val day = dayOf(it.endTime)
                sleepByDay[day] = (sleepByDay[day] ?: 0.0) + minutes
                if (it.stages.isNotEmpty()) {
                    val bucket = sleepStagesByDay.getOrPut(day) { mutableMapOf() }
                    it.stages.forEach { stage ->
                        val stageMinutes = java.time.Duration.between(stage.startTime, stage.endTime).toMinutes()
                        if (stageMinutes > 0) {
                            bucket[stage.stage] = (bucket[stage.stage] ?: 0L) + stageMinutes
                        }
                    }
                }
            }
            // 华为/三星等写入 Health Connect 的分期单独缓存；睡眠详情优先展示，并标注来源。
            sleepStagesByDay.forEach { (day, stages) ->
                val deep = (stages[SleepSessionRecord.STAGE_TYPE_DEEP] ?: 0L).toInt()
                val light = (stages[SleepSessionRecord.STAGE_TYPE_LIGHT] ?: 0L).toInt()
                val rem = (stages[SleepSessionRecord.STAGE_TYPE_REM] ?: 0L).toInt()
                val awake = ((stages[SleepSessionRecord.STAGE_TYPE_AWAKE] ?: 0L)
                        + (stages[SleepSessionRecord.STAGE_TYPE_OUT_OF_BED] ?: 0L)).toInt()
                if (deep > 0 || light > 0 || rem > 0) {
                    SleepStageStore(this).save(day, deep, light, rem, awake, System.currentTimeMillis())
                }
            }
        }
        val heartByDay = linkedMapOf<String, MutableList<Double>>()
        if (granted.contains(HealthPermission.getReadPermission(HeartRateRecord::class))) {
            hc.readRecords(ReadRecordsRequest(HeartRateRecord::class, range)).records.forEach { record ->
                record.samples.forEach { sample ->
                    heartByDay.getOrPut(dayOf(sample.time)) { mutableListOf() }.add(sample.beatsPerMinute.toDouble())
                }
            }
        }
        val spo2ByDay = linkedMapOf<String, MutableList<Double>>()
        if (granted.contains(HealthPermission.getReadPermission(OxygenSaturationRecord::class))) {
            hc.readRecords(ReadRecordsRequest(OxygenSaturationRecord::class, range)).records.forEach {
                spo2ByDay.getOrPut(dayOf(it.time)) { mutableListOf() }.add(it.percentage.value)
            }
        }
        val weightByDay = linkedMapOf<String, Double>()
        if (granted.contains(HealthPermission.getReadPermission(WeightRecord::class))) {
            hc.readRecords(ReadRecordsRequest(WeightRecord::class, range)).records.forEach {
                weightByDay[dayOf(it.time)] = it.weight.inKilograms
            }
        }
        val caloriesByDay = linkedMapOf<String, Double>()
        if (granted.contains(HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class))) {
            hc.readRecords(ReadRecordsRequest(ActiveCaloriesBurnedRecord::class, range)).records.forEach {
                caloriesByDay[dayOf(it.startTime)] = (caloriesByDay[dayOf(it.startTime)] ?: 0.0) + it.energy.inKilocalories
            }
        }
        val distanceByDay = linkedMapOf<String, Double>()
        if (granted.contains(HealthPermission.getReadPermission(DistanceRecord::class))) {
            hc.readRecords(ReadRecordsRequest(DistanceRecord::class, range)).records.forEach {
                distanceByDay[dayOf(it.startTime)] = (distanceByDay[dayOf(it.startTime)] ?: 0.0) + it.distance.inMeters
            }
        }
        val bpByDay = linkedMapOf<String, BloodPressureRecord>()
        if (granted.contains(HealthPermission.getReadPermission(BloodPressureRecord::class))) {
            hc.readRecords(ReadRecordsRequest(BloodPressureRecord::class, range)).records.forEach {
                bpByDay[dayOf(it.time)] = it
            }
        }

        fun add(type: String, value: Double, unit: String, day: String, valueText: String? = null) {
            if (value.isNaN() || value.isInfinite()) return
            val item = JSONObject()
                .put("type", type)
                .put("value", value)
                .put("unit", unit)
                .put("start_at", "${day}T00:00:00")
            if (!valueText.isNullOrBlank()) item.put("value_text", valueText)
            result.put(item)
        }
        stepsByDay.forEach { (day, value) -> add("steps", value, "count", day) }
        sleepByDay.forEach { (day, value) -> add("sleep", value, "min", day) }
        heartByDay.forEach { (day, values) -> if (values.isNotEmpty()) add("heart_rate", values.average(), "bpm", day) }
        spo2ByDay.forEach { (day, values) -> if (values.isNotEmpty()) add("spo2", values.average(), "%", day) }
        weightByDay.forEach { (day, value) -> add("weight", value, "kg", day) }
        caloriesByDay.forEach { (day, value) -> add("active_energy", value, "kcal", day) }
        distanceByDay.forEach { (day, value) -> add("distance", value, "m", day) }
        bpByDay.forEach { (day, record) ->
            val systolic = pressureValue(record.systolic)
            val diastolic = pressureValue(record.diastolic)
            val text = "${systolic.toInt()}/${diastolic.toInt()}"
            add("blood_pressure", systolic, "mmHg", day, text)
        }
        return result
    }

    private fun ensureDeviceAndSync(metrics: JSONArray) {
        api.getArray("/api/v1/devices?member_id=$memberId", object : ApiClient.ArrayCallback {
            override fun onSuccess(items: JSONArray) {
                var deviceId = ""
                for (i in 0 until items.length()) {
                    val device = items.optJSONObject(i) ?: continue
                    if (device.optString("platform") == "health_connect") {
                        deviceId = device.optString("id")
                        break
                    }
                }
                if (deviceId.isNotBlank()) {
                    syncMetrics(deviceId, metrics)
                } else {
                    val body = JSONObject()
                        .put("member_id", memberId)
                        .put("name", "Health Connect 健康数据")
                        .put("platform", "health_connect")
                        .put("device_model", "Health Connect")
                    api.post("/api/v1/devices", body, object : ApiClient.JsonCallback {
                        override fun onSuccess(data: JSONObject) {
                            val device = data.optJSONObject("device")
                            val id = device?.optString("id") ?: data.optString("id")
                            if (id.isBlank()) {
                                statusView.text = "创建健康数据源失败，请稍后重试。"
                            } else {
                                syncMetrics(id, metrics)
                            }
                        }
                        override fun onError(message: String) {
                            statusView.text = "创建健康数据源失败：$message"
                        }
                    })
                }
            }
            override fun onError(message: String) {
                statusView.text = "读取设备列表失败：$message"
            }
        })
    }

    private fun syncMetrics(deviceId: String, metrics: JSONArray) {
        val body = JSONObject().put("metrics", metrics).put("source", "health_connect")
        api.post("/api/v1/devices/$deviceId/sync", body, object : ApiClient.JsonCallback {
            override fun onSuccess(data: JSONObject) {
                statusView.text = "已同步 ${data.optInt("inserted", 0)} 条健康数据到档案。返回设备页即可看到汇总。"
            }
            override fun onError(message: String) {
                statusView.text = "同步失败：$message"
            }
        })
    }
}
