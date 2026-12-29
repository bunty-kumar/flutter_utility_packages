package com.urmila.native_reverse_geocoder

import android.content.Context
import android.location.Address
import android.location.Geocoder
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/** NativeReverseGeocoderPlugin */
class NativeReverseGeocoderPlugin :
    FlutterPlugin,
    MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newCachedThreadPool()
    private val plusCodePattern = Regex("^[A-Z0-9]{2,8}\\+[A-Z0-9]{2,4}$", RegexOption.IGNORE_CASE)
    private val embeddedPlusCodePattern = Regex("(?:^|\\s|,)[A-Z0-9]{4,8}\\+[A-Z0-9]{2,4}\\b,?\\s*", RegexOption.IGNORE_CASE)

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        context = flutterPluginBinding.applicationContext
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "native_reverse_geocoder")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "getPlatformVersion" -> {
                result.success("Android ${android.os.Build.VERSION.RELEASE}")
            }
            "reverseGeocode" -> {
                val lat = call.argument<Double>("latitude")
                val lng = call.argument<Double>("longitude")
                val localeTag = call.argument<String>("localeIdentifier")
                if (lat == null || lng == null) {
                    result.error("INVALID_ARGS", "latitude and longitude are required", null)
                    return
                }
                reverseGeocode(lat, lng, localeTag, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun reverseGeocode(lat: Double, lng: Double, localeTag: String?, result: Result) {
        val replied = AtomicBoolean(false)
        fun replyOnce(payload: Map<String, Any?>?) {
            if (replied.compareAndSet(false, true)) {
                mainHandler.post { result.success(payload) }
            }
        }

        if (!Geocoder.isPresent()) {
            replyOnce(null)
            return
        }

        val locale = if (!localeTag.isNullOrBlank()) Locale.forLanguageTag(localeTag) else Locale.getDefault()
        val geocoder = Geocoder(context, locale)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                geocoder.getFromLocation(lat, lng, 5, object : Geocoder.GeocodeListener {
                    override fun onGeocode(addresses: MutableList<Address>) {
                        val payload = buildBestPayload(addresses)
                        replyOnce(payload)
                    }

                    override fun onError(errorMessage: String?) {
                        replyOnce(null)
                    }
                })
            } catch (e: Exception) {
                replyOnce(null)
            }
        } else {
            executor.execute {
                try {
                    @Suppress("DEPRECATION")
                    val addresses = geocoder.getFromLocation(lat, lng, 5) ?: emptyList()
                    val payload = buildBestPayload(addresses)
                    replyOnce(payload)
                } catch (e: Exception) {
                    replyOnce(null)
                }
            }
        }
    }

    private fun isPlusCode(value: String?): Boolean {
        val v = value?.trim() ?: return false
        return plusCodePattern.matches(v)
    }

    private fun cleanPart(value: String?): String? {
        val v = value?.trim() ?: return null
        if (v.isEmpty() || isPlusCode(v)) return null
        return v
    }

    private fun cleanAddressLine(line: String?): String? {
        val v = line?.trim() ?: return null
        if (v.isEmpty()) return null
        val withoutPlus = v.replace(embeddedPlusCodePattern, " ").trim().trimStart(',').trim()
        val deduped = withoutPlus.split(",")
            .map { it.trim() }
            .filter { it.isNotEmpty() && !isPlusCode(it) }
            .distinctBy { it.lowercase() }
            .joinToString(", ")
        return deduped.ifEmpty { null }
    }

    private fun isJustHouseNumber(value: String?): Boolean {
        val v = value?.trim() ?: return false
        return v.length <= 3 && v.all { it.isDigit() || it == '-' || it == '/' }
    }

    private fun scoreAddress(addr: Address, index: Int, total: Int): Int {
        var score = (total - index) * 2 // Prefer closer/earlier results returned by Android Geocoder
        if (cleanPart(addr.premises) != null) score += 8
        val feat = cleanPart(addr.featureName)
        if (feat != null) {
            score += if (isJustHouseNumber(feat)) 1 else 5
        }
        if (cleanPart(addr.thoroughfare) != null) score += 3
        if (cleanPart(addr.subLocality) != null) score += 2
        if (cleanPart(addr.locality) != null) score += 1
        if (cleanAddressLine(addr.getAddressLine(0)) != null) score += 2
        return score
    }

    private fun buildBestPayload(addresses: List<Address>): Map<String, Any?>? {
        if (addresses.isEmpty()) return null

        val best = addresses.withIndex()
            .maxByOrNull { (idx, addr) -> scoreAddress(addr, idx, addresses.size) }
            ?.value ?: addresses.first()

        val name = cleanPart(best.featureName)
        val street = cleanPart(best.thoroughfare)
            ?: addresses.firstNotNullOfOrNull { cleanPart(it.thoroughfare) }
        val subLocality = cleanPart(best.subLocality)
            ?: addresses.firstNotNullOfOrNull { cleanPart(it.subLocality) }
        val locality = cleanPart(best.locality)
            ?: addresses.firstNotNullOfOrNull { cleanPart(it.locality) }
        val adminArea = cleanPart(best.adminArea)
            ?: addresses.firstNotNullOfOrNull { cleanPart(it.adminArea) }
        val postalCode = cleanPart(best.postalCode)
            ?: addresses.firstNotNullOfOrNull { cleanPart(it.postalCode) }
        val country = cleanPart(best.countryName)
            ?: addresses.firstNotNullOfOrNull { cleanPart(it.countryName) }
        val rawLine = cleanAddressLine(best.getAddressLine(0))
            ?: addresses.firstNotNullOfOrNull { cleanAddressLine(it.getAddressLine(0)) }

        val parts = linkedSetOf<String>()
        listOf(name, street, subLocality, locality, adminArea, postalCode, country).forEach { part ->
            if (!part.isNullOrBlank()) {
                val alreadyIncluded = parts.any { it.equals(part, ignoreCase = true) }
                if (!alreadyIncluded) {
                    parts.add(part)
                }
            }
        }

        val structured = parts.joinToString(", ")
        val formattedAddress = when {
            rawLine != null && rawLine.length > structured.length -> rawLine
            structured.isNotEmpty() -> structured
            else -> rawLine ?: ""
        }

        if (formattedAddress.isEmpty()) return null

        val candidates = addresses.map { addr ->
            mapOf(
                "addressLine" to addr.getAddressLine(0),
                "featureName" to addr.featureName,
                "thoroughfare" to addr.thoroughfare,
                "subThoroughfare" to addr.subThoroughfare,
                "subLocality" to addr.subLocality,
                "locality" to addr.locality,
                "subAdminArea" to addr.subAdminArea,
                "adminArea" to addr.adminArea,
                "postalCode" to addr.postalCode,
                "countryName" to addr.countryName,
                "premises" to addr.premises
            )
        }

        return mapOf(
            "formattedAddress" to formattedAddress,
            "addressLine" to rawLine,
            "name" to name,
            "street" to street,
            "subLocality" to subLocality,
            "locality" to locality,
            "administrativeArea" to adminArea,
            "postalCode" to postalCode,
            "country" to country,
            "candidates" to candidates
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        executor.shutdown()
    }
}
