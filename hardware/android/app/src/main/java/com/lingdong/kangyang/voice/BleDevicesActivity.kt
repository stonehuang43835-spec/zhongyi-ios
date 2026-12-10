package com.lingdong.kangyang.voice

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat
import com.google.android.material.button.MaterialButton
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.ArrayDeque
import java.util.Date
import java.util.Locale
import java.util.UUID

/**
 * 标准 BLE 设备接入（原生 Android，不依赖厂商账号/资质）。
 *
 * 支持 Bluetooth SIG 标准服务：
 * - 180D 心率、1810 血压、181D 体重、181B 体成分、1822 血氧、1809 体温、1808 血糖。
 * 扫描、连接、解析后通过现有 /devices/{id}/sync 写入当前成员档案。
 */
class BleDevicesActivity : AppCompatActivity() {
    private lateinit var api: ApiClient
    private lateinit var contentHost: LinearLayout
    private lateinit var devicesHost: LinearLayout
    private lateinit var statusView: TextView
    private lateinit var latestView: TextView
    private var adapter: BluetoothAdapter? = null
    private var scanner: BluetoothLeScanner? = null
    private var scanning = false
    private val scanResults = linkedMapOf<String, ScanResult>()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var gatt: BluetoothGatt? = null
    private var currentName = ""
    private var deviceId = ""
    private var memberId = ""
    private var memberName = ""
    private var connecting = false
    private var writingDescriptor = false
    private val descriptorQueue = ArrayDeque<BluetoothGattDescriptor>()
    private val lastMetricSent = mutableMapOf<String, Long>()

    private val permissionLauncher = registerForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) { result ->
        val denied = result.filterValues { !it }.keys
        if (denied.isEmpty()) {
            startScan()
        } else {
            statusView.text = "缺少蓝牙权限：${denied.joinToString("、")}。请在系统设置中允许附近设备/蓝牙权限。"
        }
    }

    private val scanCallback = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            addScanResult(result)
        }

        override fun onBatchScanResults(results: MutableList<ScanResult>) {
            results.forEach { addScanResult(it) }
        }

        override fun onScanFailed(errorCode: Int) {
            scanning = false
            statusView.text = "蓝牙扫描失败（错误码 $errorCode），请确认蓝牙已打开、定位/附近设备权限已授权。"
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        NativeUi.statusBar(this, true)
        api = ApiClient(this)
        memberId = intent?.getStringExtra("member_id").orEmpty()
        memberName = intent?.getStringExtra("member_name").orEmpty()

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

        val manager = getSystemService(BluetoothManager::class.java)
        adapter = manager?.adapter
        scanner = adapter?.bluetoothLeScanner
        renderIntro()
        updateBluetoothStatus()
        if (memberId.isBlank()) resolveMember()
    }

    override fun onDestroy() {
        stopScan()
        closeGatt()
        super.onDestroy()
    }

    private fun dp(value: Int): Int = NativeUi.dp(this, value.toFloat())

    private fun color(id: Int): Int = NativeUi.color(this, id)

    private fun buildHeader(): LinearLayout {
        val header = NativeUi.row(this)
        val back = FrameLayout(this)
        back.background = NativeUi.rounded(this, color(R.color.care_surface), 21f)
        back.addView(
            NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
            FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER)
        )
        back.setOnClickListener { finish() }
        header.addView(back, LinearLayout.LayoutParams(dp(42), dp(42)))
        val titles = NativeUi.column(this)
        titles.setPadding(dp(12), 0, 0, 0)
        titles.addView(NativeUi.eyebrow(this, "BLUETOOTH LE"))
        val title = NativeUi.title(this, "附近蓝牙设备")
        title.setPadding(0, dp(3), 0, 0)
        titles.addView(title)
        header.addView(titles, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        return header
    }

    @SuppressLint("MissingPermission")
    private fun renderIntro() {
        contentHost.removeAllViews()
        val card = NativeUi.card(this)
        val body = NativeUi.column(this)
        body.setPadding(dp(16), dp(16), dp(16), dp(16))
        body.addView(NativeUi.text(this, "连接标准蓝牙健康设备", 16f, color(R.color.care_ink), true))
        val desc = NativeUi.body(
            this,
            "支持标准 BLE 的心率带、血压计、体重秤/体脂秤、血氧仪、体温计和血糖仪。扫描后点设备连接，测量数据会按日期写入${if (memberName.isBlank()) "当前成员" else memberName}档案。"
        )
        desc.setPadding(0, dp(8), 0, 0)
        body.addView(desc)
        body.addView(NativeUi.space(this, 12))

        val scanButton = NativeUi.primaryButton(this, "扫描附近设备")
        scanButton.setOnClickListener { ensureBluetoothAndScan() }
        body.addView(scanButton)

        val debuggable = (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (debuggable) {
            val selfTest = NativeUi.ghostButton(this, "BLE 解析自检")
            val selfLp = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT
            )
            selfLp.topMargin = dp(8)
            selfTest.setLayoutParams(selfLp)
            selfTest.setOnClickListener {
                statusView.text = BleHealthParser.selfTest()
                latestView.text = "自检覆盖 HR/BP/体重/血氧/体温/血糖"
            }
            body.addView(selfTest)
        }

        statusView = NativeUi.body(this, "正在检查蓝牙…")
        statusView.setPadding(0, dp(10), 0, 0)
        body.addView(statusView)

        latestView = NativeUi.body(this, "")
        latestView.setPadding(0, dp(6), 0, 0)
        body.addView(latestView)

        val help = NativeUi.body(
            this,
            "只支持蓝牙标准健康服务（180D/1810/181D/181B/1822/1809/1808）。华为/小米等仅支持私有协议的设备不会出现在这里，也不能直接读取。"
        )
        help.setPadding(0, dp(12), 0, 0)
        body.addView(help)
        card.addView(body)
        contentHost.addView(card, cardLp())

        devicesHost = NativeUi.column(this)
        contentHost.addView(devicesHost, cardLp())
    }

    private fun cardLp(): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).also {
            it.bottomMargin = dp(12)
        }

    private fun updateBluetoothStatus() {
        if (!::statusView.isInitialized) return
        statusView.text = when {
            adapter == null -> "这台手机不支持蓝牙。"
            adapter?.isEnabled != true -> "蓝牙未打开，请先打开手机蓝牙。"
            else -> "蓝牙已就绪，点击「扫描附近设备」开始。"
        }
    }

    private fun ensureBluetoothAndScan() {
        if (adapter == null) {
            statusView.text = "这台手机不支持蓝牙。"
            return
        }
        if (!adapter!!.isEnabled) {
            statusView.text = "请先打开手机蓝牙。"
            try {
                startActivity(Intent(android.provider.Settings.ACTION_BLUETOOTH_SETTINGS))
            } catch (ignored: Exception) {
            }
            return
        }
        val missing = requiredPermissions().filter {
            ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isNotEmpty()) {
            permissionLauncher.launch(missing.toTypedArray())
            return
        }
        startScan()
    }

    private fun requiredPermissions(): List<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            listOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            listOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    @SuppressLint("MissingPermission")
    private fun startScan() {
        if (scanning) {
            stopScan()
            return
        }
        scanResults.clear()
        devicesHost.removeAllViews()
        scanner = adapter?.bluetoothLeScanner
        if (scanner == null) {
            statusView.text = "无法启动蓝牙扫描，请关闭再打开蓝牙后重试。"
            return
        }
        scanning = true
        statusView.text = "正在扫描附近标准蓝牙设备…（约 12 秒）"
        try {
            scanner!!.startScan(scanCallback)
            mainHandler.postDelayed({ stopScan() }, 12_000)
        } catch (error: Exception) {
            scanning = false
            statusView.text = "扫描失败：${error.message ?: "请检查蓝牙权限"}"
        }
    }

    @SuppressLint("MissingPermission")
    private fun stopScan() {
        if (!scanning) return
        scanning = false
        try {
            scanner?.stopScan(scanCallback)
        } catch (ignored: Exception) {
        }
        if (scanResults.isEmpty()) {
            statusView.text = "没有发现标准蓝牙设备。请让设备进入配对/测量模式，确认它使用标准 GATT 服务。"
        } else {
            statusView.text = "扫描结束，点设备右侧「连接」。"
        }
    }

    @SuppressLint("MissingPermission")
    private fun addScanResult(result: ScanResult) {
        val name = result.scanRecord?.deviceName
            ?: try { result.device.name } catch (ignored: Exception) { null }
        val services = result.scanRecord?.serviceUuids?.map { it.uuid.toString().lowercase(Locale.ROOT) }.orEmpty()
        val label = serviceLabel(services)
        // 只展示有名字或带标准健康服务的设备，避免大量匿名设备刷屏
        if (name.isNullOrBlank() && label == "未知服务") return
        scanResults[result.device.address] = result
        renderScanResults()
    }

    @SuppressLint("MissingPermission")
    private fun renderScanResults() {
        devicesHost.removeAllViews()
        val card = NativeUi.card(this)
        val body = NativeUi.column(this)
        body.setPadding(dp(16), dp(14), dp(16), dp(14))
        body.addView(NativeUi.text(this, "发现 ${scanResults.size} 台设备", 15f, color(R.color.care_ink), true))
        scanResults.values.sortedByDescending { it.rssi }.forEach { result ->
            val name = result.scanRecord?.deviceName
                ?: try { result.device.name } catch (ignored: Exception) { null }
            val services = result.scanRecord?.serviceUuids?.map { it.uuid.toString().lowercase(Locale.ROOT) }.orEmpty()
            body.addView(NativeUi.divider(this))
            val row = NativeUi.row(this)
            val texts = NativeUi.column(this)
            texts.addView(NativeUi.text(
                this,
                name?.takeIf { it.isNotBlank() } ?: "未命名 BLE 设备",
                13f, color(R.color.care_ink), true
            ))
            texts.addView(NativeUi.text(
                this,
                "${serviceLabel(services)} · 信号 ${result.rssi} dBm",
                10f, color(R.color.care_sub), false
            ))
            row.addView(texts, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
            val connect = NativeUi.ghostButton(this, if (connecting) "连接中" else "连接")
            connect.isEnabled = !connecting
            connect.setOnClickListener {
                connectDevice(result.device, name ?: "BLE 设备")
            }
            row.addView(connect, LinearLayout.LayoutParams(dp(78), ViewGroup.LayoutParams.WRAP_CONTENT))
            body.addView(row)
        }
        card.addView(body)
        devicesHost.addView(card)
    }

    private fun serviceLabel(services: List<String>): String {
        val labels = mutableListOf<String>()
        if (services.any { it.contains("180d") }) labels += "心率"
        if (services.any { it.contains("1810") }) labels += "血压"
        if (services.any { it.contains("181d") }) labels += "体重"
        if (services.any { it.contains("181b") }) labels += "体成分"
        if (services.any { it.contains("1822") }) labels += "血氧"
        if (services.any { it.contains("1809") }) labels += "体温"
        if (services.any { it.contains("1808") }) labels += "血糖"
        return if (labels.isEmpty()) "未知服务" else labels.joinToString(" / ")
    }

    @SuppressLint("MissingPermission")
    private fun connectDevice(device: BluetoothDevice, name: String) {
        if (connecting) return
        stopScan()
        closeGatt()
        connecting = true
        currentName = name
        statusView.text = "正在连接 $name…"
        try {
            gatt = device.connectGatt(this, false, gattCallback, BluetoothDevice.TRANSPORT_LE)
        } catch (error: Exception) {
            connecting = false
            statusView.text = "连接失败：${error.message ?: "请确认蓝牙权限"}"
        }
    }

    private val gattCallback = object : BluetoothGattCallback() {
        @SuppressLint("MissingPermission")
        override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                statusView.text = "已连接，正在读取服务…"
                try {
                    gatt.discoverServices()
                } catch (error: Exception) {
                    statusView.text = "发现服务失败：${error.message}"
                }
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                connecting = false
                statusView.text = "设备已断开连接。可以重新扫描并连接。"
                closeGatt()
            }
        }

        @SuppressLint("MissingPermission")
        override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
            if (status != BluetoothGatt.GATT_SUCCESS) {
                statusView.text = "读取 GATT 服务失败（状态 $status）。"
                return
            }
            connecting = false
            val enabled = mutableListOf<String>()
            for (service in gatt.services) {
                val label = serviceLabel(listOf(service.uuid.toString().lowercase(Locale.ROOT)))
                if (label == "未知服务") continue
                for (characteristic in service.characteristics) {
                    val uuid = characteristic.uuid.toString().lowercase(Locale.ROOT)
                    if (!isHealthCharacteristic(uuid)) continue
                    try {
                        gatt.setCharacteristicNotification(characteristic, true)
                        val descriptor = characteristic.getDescriptor(CCCD) ?: continue
                        descriptor.value = if (characteristic.properties and BluetoothGattCharacteristic.PROPERTY_INDICATE != 0) {
                            BluetoothGattDescriptor.ENABLE_INDICATION_VALUE
                        } else {
                            BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                        }
                        descriptorQueue.addLast(descriptor)
                        enabled += serviceLabel(listOf(service.uuid.toString().lowercase(Locale.ROOT)))
                    } catch (ignored: Exception) {
                    }
                }
            }
            if (enabled.isEmpty()) {
                statusView.text = "已连接，但没有发现标准心率/血压/体重/血氧/体温/血糖服务。该设备可能使用厂商私有协议，不能直接读取。"
                return
            }
            statusView.text = "已连接 ${enabled.distinct().joinToString("、")}，请开始测量…"
            writeNextDescriptor()
        }

        @Deprecated("Deprecated in API 33")
        override fun onDescriptorWrite(gatt: BluetoothGatt, descriptor: BluetoothGattDescriptor, status: Int) {
            writingDescriptor = false
            writeNextDescriptor()
        }

        @Deprecated("Deprecated in API 33")
        @Suppress("DEPRECATION")
        override fun onCharacteristicChanged(gatt: BluetoothGatt, characteristic: BluetoothGattCharacteristic) {
            val value = characteristic.value ?: return
            handleCharacteristic(characteristic.uuid.toString().lowercase(Locale.ROOT), value)
        }

        @Deprecated("Deprecated in API 33")
        @Suppress("DEPRECATION")
        override fun onCharacteristicRead(gatt: BluetoothGatt, characteristic: BluetoothGattCharacteristic, status: Int) {
            if (status == BluetoothGatt.GATT_SUCCESS) {
                val value = characteristic.value ?: return
                handleCharacteristic(characteristic.uuid.toString().lowercase(Locale.ROOT), value)
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun writeNextDescriptor() {
        if (writingDescriptor) return
        val descriptor = if (descriptorQueue.isEmpty()) null else descriptorQueue.removeFirst() ?: return
        writingDescriptor = true
        try {
            gatt?.writeDescriptor(descriptor)
        } catch (ignored: Exception) {
            writingDescriptor = false
            writeNextDescriptor()
        }
    }

    private fun isHealthCharacteristic(uuid: String): Boolean =
        BleHealthParser.isHealthCharacteristic(uuid)

    private fun handleCharacteristic(uuid: String, value: ByteArray) {
        try {
            val metrics = BleHealthParser.parse(uuid, value)
            if (metrics.isEmpty()) return
            metrics.forEach { metric ->
                if (metric.type != "blood_pressure_mean") {
                    publishMetric(metric.type, metric.value, metric.unit, metric.valueText, metric.context)
                }
            }
            metrics.firstOrNull()?.let { metric ->
                latestView.text = "最近测量：${metricLabel(metric.type)} ${formatValue(metric.value)} ${metric.unit}"
            }
        } catch (error: Exception) {
            latestView.text = "解析数据失败：${error.message ?: "格式不支持"}"
        }
    }

    private fun parseHeartRate(value: ByteArray) {
        if (value.size < 2) return
        val flags = value[0].toInt() and 0xff
        var offset = 1
        val bpm = if (flags and 0x01 != 0) {
            if (value.size < offset + 2) return
            val v = readUInt16LE(value, offset); offset += 2; v
        } else {
            (value[offset].toInt() and 0xff).also { offset++ }
        }
        // 跳过 energy expended / RR 字段，避免误读
        if (flags and 0x08 != 0) offset += 2
        publishMetric("heart_rate", bpm.toDouble(), "bpm")
    }

    private fun parseBloodPressure(value: ByteArray) {
        if (value.size < 7) return
        val flags = value[0].toInt() and 0xff
        val kPa = flags and 0x01 != 0
        var offset = 1
        val systolicRaw = readUInt16LE(value, offset); offset += 2
        val diastolicRaw = readUInt16LE(value, offset); offset += 2
        val meanRaw = readUInt16LE(value, offset); offset += 2
        val factor = if (kPa) 7.50062 else 1.0
        val systolic = sfloat(systolicRaw) * factor
        val diastolic = sfloat(diastolicRaw) * factor
        val mean = sfloat(meanRaw) * factor
        if (systolic <= 0 || diastolic <= 0) return
        publishMetric("blood_pressure", systolic, "mmHg", "${systolic.toInt()}/${diastolic.toInt()}")
        if (flags and 0x02 != 0) offset += 7
        if (flags and 0x04 != 0 && value.size > offset + 2) {
            val pulse = sfloat(readUInt16LE(value, offset))
            if (pulse > 0) publishMetric("heart_rate", pulse, "bpm", context = "blood_pressure")
        }
        latestView.text = "血压 ${systolic.toInt()}/${diastolic.toInt()} mmHg，平均 ${mean.toInt()}"
    }

    private fun parseWeight(value: ByteArray, bodyComposition: Boolean) {
        if (value.isNotEmpty() && bodyComposition) {
            // Body Composition Measurement 2A9C：按 flags 跳过体脂/时间/用户字段后读体重
            val flags = value[0].toInt() and 0xff
            var offset = 1
            if (flags and 0x01 != 0) offset += 2 // body fat percentage
            if (flags and 0x02 != 0) offset += 7 // timestamp
            if (flags and 0x04 != 0) offset += 1 // user id
            if (flags and 0x08 == 0 || value.size < offset + 2) return
            val imperial = flags and 0x40 != 0
            val raw = readUInt16LE(value, offset)
            if (raw == 0xffff) return
            val kg = if (imperial) raw * 0.01 * 0.45359237 else raw * 0.005
            if (kg <= 0) return
            publishMetric("weight", kg, "kg")
            latestView.text = "体重 ${String.format(Locale.CHINA, "%.2f", kg)} kg"
            return
        }
        if (value.size < 3) return
        val flags = value[0].toInt() and 0xff
        val imperial = flags and 0x01 != 0
        val raw = readUInt16LE(value, 1)
        if (raw == 0xffff) return
        val kg = if (imperial) raw * 0.01 * 0.45359237 else raw * 0.005
        if (kg <= 0) return
        publishMetric("weight", kg, "kg")
        latestView.text = "体重 ${String.format(Locale.CHINA, "%.2f", kg)} kg"
    }

    private fun parsePulseOximeter(value: ByteArray) {
        if (value.size < 5) return
        val flags = value[0].toInt() and 0xff
        var offset = 1
        val spo2 = sfloat(readUInt16LE(value, offset)); offset += 2
        val pulse = sfloat(readUInt16LE(value, offset))
        if (spo2 > 0) publishMetric("spo2", spo2, "%")
        if (pulse > 0) publishMetric("heart_rate", pulse, "bpm", context = "pulse_oximeter")
        latestView.text = "血氧 ${spo2.toInt()}% · 脉率 ${pulse.toInt()} bpm"
    }

    private fun parseTemperature(value: ByteArray) {
        if (value.size < 5) return
        val flags = value[0].toInt() and 0xff
        var temperature = float32(value, 1)
        if (flags and 0x01 != 0) temperature = (temperature - 32.0) * 5.0 / 9.0
        if (temperature.isNaN() || temperature <= 0 || temperature > 50) return
        publishMetric("temperature", temperature, "°C")
        latestView.text = "体温 ${String.format(Locale.CHINA, "%.1f", temperature)} °C"
    }

    private fun parseGlucose(value: ByteArray) {
        // 2A18: flags(1), sequence(2), base time(7), concentration SFLOAT(2), type/location(1)
        if (value.size < 13) return
        val flags = value[0].toInt() and 0xff
        val offset = 1 + 2 + 7
        val raw = readUInt16LE(value, offset)
        val glucose = sfloat(raw)
        if (glucose <= 0) return
        // bit0=0: kg/L, bit0=1: mol/L
        val mmol = if (flags and 0x01 != 0) glucose * 1000.0 else glucose * 1000.0 / 0.180156
        publishMetric("glucose", mmol, "mmol/L")
        latestView.text = "血糖 ${String.format(Locale.CHINA, "%.1f", mmol)} mmol/L"
    }

    private fun publishMetric(type: String, value: Double, unit: String, valueText: String? = null, context: String? = null) {
        if (!value.isFinite() || value <= 0) return
        latestView.text = "最近测量：${metricLabel(type)} ${formatValue(value)} $unit"
        val now = System.currentTimeMillis()
        val previous = lastMetricSent[type] ?: 0L
        if (type == "heart_rate" && now - previous < 5_000) return
        lastMetricSent[type] = now
        syncMetric(type, value, unit, valueText, context)
    }

    private fun metricLabel(type: String): String = when (type) {
        "heart_rate" -> "心率"
        "blood_pressure" -> "血压"
        "weight" -> "体重"
        "spo2" -> "血氧"
        "temperature" -> "体温"
        "glucose" -> "血糖"
        else -> type
    }

    private fun formatValue(value: Double): String =
        if (value >= 100) value.toInt().toString() else String.format(Locale.CHINA, "%.1f", value)

    private fun ensureDevice(onReady: (String) -> Unit) {
        if (deviceId.isNotBlank()) {
            onReady(deviceId)
            return
        }
        if (memberId.isBlank()) {
            statusView.text = "还没有成员档案，无法写入设备数据。"
            return
        }
        api.getArray("/api/v1/devices?member_id=$memberId", object : ApiClient.ArrayCallback {
            override fun onSuccess(items: JSONArray) {
                for (i in 0 until items.length()) {
                    val item = items.optJSONObject(i) ?: continue
                    if (item.optString("name") == currentName && item.optString("platform") == "generic") {
                        deviceId = item.optString("id")
                        onReady(deviceId)
                        return
                    }
                }
                createDevice(onReady)
            }
            override fun onError(message: String) {
                statusView.text = "读取设备列表失败：$message"
            }
        })
    }

    private fun createDevice(onReady: (String) -> Unit) {
        val body = JSONObject()
            .put("member_id", memberId)
            .put("name", currentName.ifBlank { "BLE 健康设备" })
            .put("platform", "generic")
            .put("device_model", "BLE Standard")
        api.post("/api/v1/devices", body, object : ApiClient.JsonCallback {
            override fun onSuccess(data: JSONObject) {
                val device = data.optJSONObject("device")
                val id = device?.optString("id") ?: data.optString("id")
                if (id.isBlank()) {
                    statusView.text = "设备登记失败：服务未返回设备 ID"
                } else {
                    deviceId = id
                    onReady(id)
                }
            }
            override fun onError(message: String) {
                statusView.text = "设备登记失败：$message"
            }
        })
    }

    private fun syncMetric(type: String, value: Double, unit: String, valueText: String?, context: String?) {
        ensureDevice { id ->
            try {
                val metric = JSONObject()
                    .put("type", type)
                    .put("value", value)
                    .put("unit", unit)
                    .put("start_at", SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).format(Date()))
                if (!valueText.isNullOrBlank()) metric.put("value_text", valueText)
                if (!context.isNullOrBlank()) metric.put("context", context)
                val body = JSONObject()
                    .put("metrics", JSONArray().put(metric))
                    .put("source", "ble")
                statusView.text = "正在同步${metricLabel(type)}…"
                api.post("/api/v1/devices/$id/sync", body, object : ApiClient.JsonCallback {
                    override fun onSuccess(data: JSONObject) {
                        statusView.text = "已同步${metricLabel(type)}到健康档案。"
                    }
                    override fun onError(message: String) {
                        statusView.text = "同步失败：$message"
                    }
                })
            } catch (error: Exception) {
                statusView.text = "同步失败：${error.message}"
            }
        }
    }

    private fun resolveMember() {
        api.get("/api/v1/onboarding/status", object : ApiClient.JsonCallback {
            override fun onSuccess(data: JSONObject) {
                memberId = data.optString("member_id")
                if (memberName.isBlank()) memberName = data.optString("family_name")
            }
            override fun onError(message: String) { }
        })
    }

    @SuppressLint("MissingPermission")
    private fun closeGatt() {
        try {
            gatt?.disconnect()
            gatt?.close()
        } catch (ignored: Exception) {
        }
        gatt = null
        descriptorQueue.clear()
        writingDescriptor = false
    }

    private fun readUInt16LE(data: ByteArray, offset: Int): Int =
        (data[offset].toInt() and 0xff) or ((data[offset + 1].toInt() and 0xff) shl 8)

    private fun sfloat(raw: Int): Double {
        var mantissa = raw and 0x0fff
        var exponent = (raw shr 12) and 0x0f
        if (exponent >= 8) exponent -= 16
        if (mantissa >= 0x0800) mantissa -= 0x1000
        return when {
            mantissa == 0x07ff -> Double.NaN
            mantissa == 0x0800 -> Double.POSITIVE_INFINITY
            mantissa == 0x0801 -> Double.NEGATIVE_INFINITY
            else -> mantissa * Math.pow(10.0, exponent.toDouble())
        }
    }

    private fun float32(data: ByteArray, offset: Int): Double {
        val raw = (data[offset].toInt() and 0xff) or
            ((data[offset + 1].toInt() and 0xff) shl 8) or
            ((data[offset + 2].toInt() and 0xff) shl 16) or
            ((data[offset + 3].toInt() and 0xff) shl 24)
        var mantissa = raw and 0x00ffffff
        var exponent = (raw shr 24) and 0xff
        if (exponent >= 128) exponent -= 256
        if (mantissa >= 0x00800000) mantissa -= 0x01000000
        return when {
            mantissa == 0x007fffff -> Double.NaN
            mantissa == 0x00800000 -> Double.POSITIVE_INFINITY
            mantissa == 0x00800001 -> Double.NEGATIVE_INFINITY
            else -> mantissa * Math.pow(10.0, exponent.toDouble())
        }
    }

    companion object {
        private val CCCD: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
    }
}
