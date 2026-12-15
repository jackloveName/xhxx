package com.app.rhxj

import android.content.Intent
import android.location.Address
import android.location.Geocoder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val SYSTEM_SETTINGS_CHANNEL =
            "com.app.rhxj/system_settings"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SYSTEM_SETTINGS_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openNotifications" -> {
                    result.success(openNotificationSettings())
                }
                "reverseGeocode" -> {
                    val latitude = call.argument<Double>("latitude")
                    val longitude = call.argument<Double>("longitude")
                    if (latitude == null || longitude == null) {
                        result.error("invalid_coordinate", "坐标参数无效", null)
                    } else {
                        reverseGeocode(latitude, longitude, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun reverseGeocode(
        latitude: Double,
        longitude: Double,
        result: MethodChannel.Result,
    ) {
        if (!Geocoder.isPresent()) {
            result.success(null)
            return
        }
        try {
            val geocoder = Geocoder(this, Locale.SIMPLIFIED_CHINESE)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                geocoder.getFromLocation(
                    latitude,
                    longitude,
                    1,
                    object : Geocoder.GeocodeListener {
                        override fun onGeocode(addresses: MutableList<Address>) {
                            result.success(addressPayload(addresses.firstOrNull()))
                        }

                        override fun onError(errorMessage: String?) {
                            result.success(null)
                        }
                    },
                )
            } else {
                Thread {
                    val address = try {
                        @Suppress("DEPRECATION")
                        geocoder.getFromLocation(latitude, longitude, 1)?.firstOrNull()
                    } catch (_: Exception) {
                        null
                    }
                    Handler(Looper.getMainLooper()).post {
                        result.success(addressPayload(address))
                    }
                }.start()
            }
        } catch (_: Exception) {
            result.success(null)
        }
    }

    private fun formatAddress(address: Address?): String? {
        if (address == null) return null
        return joinAddressParts(
            address.adminArea,
            address.locality,
            address.subLocality,
            address.thoroughfare,
            address.subThoroughfare,
            address.featureName,
        )
    }

    private fun formatDetail(address: Address?): String? {
        if (address == null) return null
        return joinAddressParts(
            address.thoroughfare,
            address.subThoroughfare,
            address.featureName,
        )
    }

    private fun joinAddressParts(vararg parts: String?): String? {
        return parts
            .asList()
            .filterNotNull()
            .map(String::trim)
            .filter(String::isNotEmpty)
            .distinct()
            .joinToString(" ")
            .ifEmpty { null }
    }

    private fun addressPayload(address: Address?): Map<String, String?>? {
        if (address == null) return null
        return mapOf(
            "name" to (address.featureName
                ?: address.thoroughfare
                ?: address.subLocality
                ?: address.locality),
            "address" to formatAddress(address),
            "province" to address.adminArea,
            "city" to (address.locality ?: address.subAdminArea),
            "area" to address.subLocality,
            "detail" to formatDetail(address),
        )
    }

    private fun openNotificationSettings(): Boolean {
        val notificationIntent = Intent(
            Settings.ACTION_APP_NOTIFICATION_SETTINGS,
        ).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        try {
            startActivity(notificationIntent)
            return true
        } catch (_: Exception) {
            val appSettingsIntent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:$packageName"),
            )
            return try {
                startActivity(appSettingsIntent)
                true
            } catch (_: Exception) {
                false
            }
        }
    }
}
