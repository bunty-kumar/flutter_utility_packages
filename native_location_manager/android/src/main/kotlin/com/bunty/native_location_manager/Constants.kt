package com.bunty.native_location_manager

internal object Constants {

    // Channel
    const val METHOD_CHANNEL = "com.bunty.native_location_manager/methods"

    // Methods
    const val METHOD_ENSURE_LOCATION = "ensureLocation"

    // Response Keys
    const val KEY_SUCCESS = "success"
    const val KEY_LATITUDE = "latitude"
    const val KEY_LONGITUDE = "longitude"
    const val KEY_ACCURACY = "accuracy"
    const val KEY_FAILURE = "failure"

    // Failure Reasons
    const val FAIL_PERMISSION_DENIED = "permissionDenied"
    const val FAIL_PERMISSION_DENIED_FOREVER = "permissionDeniedForever"
    const val FAIL_LOCATION_SERVICE_DISABLED = "locationServiceDisabled"
    const val FAIL_LOCATION_UNAVAILABLE = "locationUnavailable"
    const val FAIL_TIMEOUT = "timeout"
    const val FAIL_CANCELLED = "cancelled"
    const val FAIL_UNKNOWN = "unknown"
}