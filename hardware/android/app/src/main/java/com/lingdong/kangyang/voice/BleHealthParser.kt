package com.lingdong.kangyang.voice

import java.util.Locale

/** One normalized measurement decoded from a standard Bluetooth GATT characteristic. */
data class BleMetric(
    val type: String,
    val value: Double,
    val unit: String,
    val valueText: String? = null,
    val context: String? = null,
)

/**
 * Pure parser for Bluetooth SIG health characteristics.
 *
 * Characteristic UUIDs (short form):
 * - 2A37 Heart Rate Measurement
 * - 2A35 Blood Pressure Measurement
 * - 2A9D Weight Measurement
 * - 2A9C Body Composition Measurement
 * - 2A5E PLX Spot-check Measurement
 * - 2A5F PLX Continuous Measurement
 * - 2A1C Temperature Measurement
 * - 2A18 Glucose Measurement
 */
object BleHealthParser {
    fun parse(uuid: String, value: ByteArray): List<BleMetric> {
        return when {
            uuid.contains("2a37") -> parseHeartRate(value)
            uuid.contains("2a35") -> parseBloodPressure(value)
            uuid.contains("2a9d") -> parseWeight(value, bodyComposition = false)
            uuid.contains("2a9c") -> parseWeight(value, bodyComposition = true)
            uuid.contains("2a5e") || uuid.contains("2a5f") -> parsePulseOximeter(value)
            uuid.contains("2a1c") -> parseTemperature(value)
            uuid.contains("2a18") -> parseGlucose(value)
            else -> emptyList()
        }
    }

    fun isHealthCharacteristic(uuid: String): Boolean {
        return uuid.contains("2a37") || uuid.contains("2a35") || uuid.contains("2a9d") ||
            uuid.contains("2a9c") || uuid.contains("2a5e") || uuid.contains("2a5f") ||
            uuid.contains("2a1c") || uuid.contains("2a18")
    }

    private fun parseHeartRate(value: ByteArray): List<BleMetric> {
        if (value.size < 2) return emptyList()
        val flags = value[0].toInt() and 0xff
        var offset = 1
        val bpm = if (flags and 0x01 != 0) {
            if (value.size < offset + 2) return emptyList()
            readUInt16LE(value, offset).also { offset += 2 }
        } else {
            (value[offset].toInt() and 0xff).also { offset++ }
        }
        if (bpm <= 0) return emptyList()
        return listOf(BleMetric("heart_rate", bpm.toDouble(), "bpm"))
    }

    private fun parseBloodPressure(value: ByteArray): List<BleMetric> {
        if (value.size < 7) return emptyList()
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
        if (systolic <= 0 || diastolic <= 0 || !systolic.isFinite() || !diastolic.isFinite()) return emptyList()
        val metrics = mutableListOf(
            BleMetric("blood_pressure", systolic, "mmHg", "${systolic.toInt()}/${diastolic.toInt()}")
        )
        if (flags and 0x02 != 0) offset += 7 // timestamp
        if (flags and 0x04 != 0 && value.size > offset + 2) {
            val pulse = sfloat(readUInt16LE(value, offset))
            if (pulse > 0 && pulse.isFinite()) {
                metrics += BleMetric("heart_rate", pulse, "bpm", context = "blood_pressure")
            }
        }
        if (mean > 0 && mean.isFinite()) {
            metrics += BleMetric("blood_pressure_mean", mean, "mmHg")
        }
        return metrics
    }

    private fun parseWeight(value: ByteArray, bodyComposition: Boolean): List<BleMetric> {
        if (value.isEmpty()) return emptyList()
        val flags = value[0].toInt() and 0xff
        var offset = 1
        var weightPresent = true
        if (bodyComposition) {
            if (flags and 0x01 != 0) offset += 2 // body fat percentage
            if (flags and 0x02 != 0) offset += 7 // timestamp
            if (flags and 0x04 != 0) offset += 1 // user ID
            weightPresent = flags and 0x08 != 0
        }
        if (!weightPresent || value.size < offset + 2) return emptyList()
        val imperial = if (bodyComposition) flags and 0x40 != 0 else flags and 0x01 != 0
        val raw = readUInt16LE(value, offset)
        if (raw == 0xffff) return emptyList()
        val kg = if (imperial) raw * 0.01 * 0.45359237 else raw * 0.005
        if (kg <= 0 || !kg.isFinite()) return emptyList()
        return listOf(BleMetric("weight", kg, "kg"))
    }

    private fun parsePulseOximeter(value: ByteArray): List<BleMetric> {
        if (value.size < 5) return emptyList()
        val spo2 = sfloat(readUInt16LE(value, 1))
        val pulse = sfloat(readUInt16LE(value, 3))
        val metrics = mutableListOf<BleMetric>()
        if (spo2 > 0 && spo2.isFinite()) metrics += BleMetric("spo2", spo2, "%")
        if (pulse > 0 && pulse.isFinite()) metrics += BleMetric("heart_rate", pulse, "bpm", context = "pulse_oximeter")
        return metrics
    }

    private fun parseTemperature(value: ByteArray): List<BleMetric> {
        if (value.size < 5) return emptyList()
        val flags = value[0].toInt() and 0xff
        var temperature = float32(value, 1)
        if (flags and 0x01 != 0) temperature = (temperature - 32.0) * 5.0 / 9.0
        if (temperature.isNaN() || temperature <= 0 || temperature > 50) return emptyList()
        return listOf(BleMetric("temperature", temperature, "°C"))
    }

    private fun parseGlucose(value: ByteArray): List<BleMetric> {
        // flags(1), sequence(2), base time(7), concentration SFLOAT(2), type/location(1)
        if (value.size < 13) return emptyList()
        val flags = value[0].toInt() and 0xff
        val offset = 1 + 2 + 7
        val glucose = sfloat(readUInt16LE(value, offset))
        if (glucose <= 0 || !glucose.isFinite()) return emptyList()
        val mmol = if (flags and 0x01 != 0) glucose * 1000.0 else glucose * 1000.0 / 0.180156
        if (mmol <= 0 || !mmol.isFinite()) return emptyList()
        return listOf(BleMetric("glucose", mmol, "mmol/L"))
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

    /** Deterministic parser self-test used by the debug build and release smoke test. */
    fun selfTest(): String {
        val failures = mutableListOf<String>()
        fun check(name: String, condition: Boolean) {
            if (!condition) failures += name
        }

        val hr = parse("2a37", byteArrayOf(0x00, 72))
        check("HR", hr.any { it.type == "heart_rate" && it.value == 72.0 })

        val bp = parse(
            "2a35",
            byteArrayOf(0x00, 120, 0, 80, 0, 93, 0)
        )
        check("BP", bp.any { it.type == "blood_pressure" && it.value == 120.0 })
        check("BP text", bp.any { it.valueText == "120/80" })

        val weight = parse("2a9d", byteArrayOf(0x00, 0x98.toByte(), 0x3a))
        check("weight", weight.any { it.type == "weight" && kotlin.math.abs(it.value - 75.0) < 0.01 })

        val spo2 = parse(
            "2a5e",
            byteArrayOf(0x00, 98, 0, 72, 0)
        )
        check("spo2", spo2.any { it.type == "spo2" && it.value == 98.0 })
        check("pulse", spo2.any { it.type == "heart_rate" && it.value == 72.0 })

        // FLOAT 36.5 = mantissa 365, exponent -1
        val temp = parse(
            "2a1c",
            byteArrayOf(0x00, 0x6d, 0x01, 0x00, 0xff.toByte())
        )
        check("temp", temp.any { it.type == "temperature" && kotlin.math.abs(it.value - 36.5) < 0.01 })

        // Concentration 0.0009 kg/L = SFLOAT 9 x 10^-4 -> 5.0 mmol/L
        val glucose = parse(
            "2a18",
            byteArrayOf(0x00, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x09, 0xc0.toByte(), 0)
        )
        check("glucose", glucose.any { it.type == "glucose" && kotlin.math.abs(it.value - 5.0) < 0.2 })

        return if (failures.isEmpty()) {
            "BLE 解析自检通过：HR/BP/体重/血氧/体温/血糖"
        } else {
            "BLE 解析自检失败：" + failures.joinToString("、")
        }
    }
}
