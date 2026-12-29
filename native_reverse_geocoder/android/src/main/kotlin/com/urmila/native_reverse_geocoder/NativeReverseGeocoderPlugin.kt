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

/** NativeReverseGeocoderPlugin */
class NativeReverseGeocoderPlugin :
    FlutterPlugin,
    MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newCachedThreadPool()
    private val plusCodePattern = Regex("^[A-Z0-9]{2,8}\\+[A-Z0-9]{2,4}$", RegexOption.IGNORE_CASE)
    private val leadingPlusCodePattern = Regex("^[A-Z0-9]{2,8}\\+[A-Z0-9]{2,4},?\\s*", RegexOption.IGNORE_CASE)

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
        if (!Geocoder.isPresent()) {
            mainHandler.post { result.success(null) }
            return
        }

        val locale = if (!localeTag.isNullOrBlank()) Locale.forLanguageTag(localeTag) else Locale.getDefault()
        val geocoder = Geocoder(context, locale)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                geocoder.getFromLocation(lat, lng, 5, object : Geocoder.GeocodeListener {
                    override fun onGeocode(addresses: MutableList<Address>) {
                        val payload = buildBestPayload(addresses)
                        mainHandler.post { result.success(payload) }
                    }

                    override fun onError(errorMessage: String?) {
                        mainHandler.post { result.success(null) }
                    }
                })
            } catch (e: Exception) {
                mainHandler.post { result.success(null) }
            }
        } else {
            executor.execute {
                try {
                    @Suppress("DEPRECATION")
                    val addresses = geocoder.getFromLocation(lat, lng, 5) ?: emptyList()
                    val payload = buildBestPayload(addresses)
                    mainHandler.post { result.success(payload) }
                } catch (e: Exception) {
                    mainHandler.post { result.success(null) }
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
        val cleaned = v.replace(leadingPlusCodePattern, "").trim()
        return cleaned.ifEmpty { null }
    }

    private fun scoreAddress(addr: Address): Int {
        var score = 0
        if (cleanPart(addr.featureName) != null) score += 3
        if (cleanPart(addr.thoroughfare) != null) score += 3
        if (cleanPart(addr.subLocality) != null) score += 2
        if (cleanPart(addr.locality) != null) score += 1
        if (cleanAddressLine(addr.getAddressLine(0)) != null) score += 2
        return score
    }

    private fun buildBestPayload(addresses: List<Address>): Map<String, Any?>? {
        if (addresses.isEmpty()) return null

        val best = addresses.maxByOrNull { scoreAddress(it) } ?: addresses.first()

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

        return mapOf(
            "formattedAddress" to formattedAddress,
            "addressLine" to rawLine,
            "name" to name,
            "street" to street,
            "subLocality" to subLocality,
            "locality" to locality,
            "administrativeArea" to adminArea,
            "postalCode" to postalCode,
            "country" to country
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }
}
