package com.bunty.native_location_manager

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.AlertDialog
import android.app.Application
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import androidx.annotation.NonNull
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.google.android.gms.common.api.ResolvableApiException
import com.google.android.gms.location.FusedLocationProviderClient
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult as GmsLocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.LocationSettingsRequest
import com.google.android.gms.location.Priority
import com.google.android.gms.location.SettingsClient
import com.google.android.gms.tasks.CancellationTokenSource
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

class NativeLocationManagerPlugin : FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.ActivityResultListener,
    PluginRegistry.RequestPermissionsResultListener,
    Application.ActivityLifecycleCallbacks {

    companion object {
        private const val TAG = "NativeLocationManager"
        private const val PREFS_NAME = "native_location_manager_prefs"
        private const val KEY_PERMISSION_REQUESTED_BEFORE = "requested_permission_before"

        private const val REQUEST_CODE_PERMISSION = 9875
        private const val REQUEST_CODE_LOCATION_SETTINGS = 9876
        private const val DEFAULT_TIMEOUT_MS = 15000L
    }

    private enum class RequestState {
        IDLE,
        CHECKING_LOCATION_SERVICES,
        CHECKING_PERMISSION,
        WAITING_FOR_USER_ACTION,
        WAITING_FOR_SETTINGS_RETURN,
        GETTING_FRESH_LOCATION,
        COMPLETED
    }

    @Volatile
    private var currentState: RequestState = RequestState.IDLE

    private lateinit var channel: MethodChannel
    private var context: Context? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var activity: Activity? = null

    private var pendingResult: MethodChannel.Result? = null

    private var fusedLocationClient: FusedLocationProviderClient? = null
    private var cancellationTokenSource: CancellationTokenSource? = null
    private var locationCallback: LocationCallback? = null
    private val handler = Handler(Looper.getMainLooper())
    private var timeoutRunnable: Runnable? = null

    private var isWaitingForSettingsReturn = false
    private var activeDialog: AlertDialog? = null

    override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        Log.d(TAG, "[STEP] onAttachedToEngine called")
        try {
            context = binding.applicationContext
            channel = MethodChannel(binding.binaryMessenger, Constants.METHOD_CHANNEL)
            channel.setMethodCallHandler(this)
            Log.d(TAG, "[SUCCESS] MethodChannel registered successfully")
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception in onAttachedToEngine", e)
        }
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        Log.d(TAG, "[STEP] onDetachedFromEngine called")
        try {
            channel.setMethodCallHandler(null)
            completeRequest(false, null, null, null, Constants.FAIL_UNKNOWN)
            context = null
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception in onDetachedFromEngine", e)
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        Log.d(TAG, "[STEP] onMethodCall received method: ${call.method}")
        when (call.method) {
            Constants.METHOD_ENSURE_LOCATION -> {
                handleEnsureLocation(call, result)
            }
            else -> result.notImplemented()
        }
    }

    @Synchronized
    private fun handleEnsureLocation(call: MethodCall, result: MethodChannel.Result) {
        Log.d(TAG, "[STEP] handleEnsureLocation called (currentState=$currentState)")

        if (currentState != RequestState.IDLE || pendingResult != null) {
            Log.d(TAG, "[WARNING] Request active ($currentState). Rejecting concurrent call with 'cancelled'")
            result.success(
                mapOf(
                    Constants.KEY_SUCCESS to false,
                    Constants.KEY_LATITUDE to null,
                    Constants.KEY_LONGITUDE to null,
                    Constants.KEY_ACCURACY to null,
                    Constants.KEY_FAILURE to Constants.FAIL_CANCELLED
                )
            )
            return
        }

        pendingResult = result
        currentState = RequestState.CHECKING_LOCATION_SERVICES
        Log.d(TAG, "[STATE MACHINE] Transitioned to CHECKING_LOCATION_SERVICES")

        val timeoutMillis = try {
            (call.argument<Number>("timeout")?.toLong()) ?: DEFAULT_TIMEOUT_MS
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception parsing timeout parameter", e)
            DEFAULT_TIMEOUT_MS
        }

        Log.d(TAG, "[STEP] Starting timeout timer for ${timeoutMillis}ms")
        startTimeout(timeoutMillis)

        // MANDATORY SEQUENCE: Step 1 (Check Location Services FIRST)
        checkGpsFirstThenPermissions()
    }

    // MANDATORY STEP 1: Check Location Services (GPS) FIRST
    private fun checkGpsFirstThenPermissions() {
        Log.d(TAG, "[STEP 1] Checking Location Services (GPS) first...")
        currentState = RequestState.CHECKING_LOCATION_SERVICES
        val act = activity
        val ctx = context ?: act ?: run {
            Log.e(TAG, "[ERROR] Context and Activity are both null in checkGpsFirstThenPermissions")
            sendFailure(Constants.FAIL_UNKNOWN)
            return
        }

        try {
            val locationRequest = LocationRequest.Builder(
                Priority.PRIORITY_HIGH_ACCURACY,
                5000L
            ).build()

            val settingsRequest = LocationSettingsRequest.Builder()
                .addLocationRequest(locationRequest)
                .setAlwaysShow(true)
                .build()

            val client: SettingsClient = LocationServices.getSettingsClient(ctx)
            client.checkLocationSettings(settingsRequest)
                .addOnSuccessListener {
                    Log.d(TAG, "[STEP 1 SUCCESS] Location Services (GPS) are ENABLED -> Proceeding to STEP 2 (Permission check)")
                    processPermissionStep()
                }
                .addOnFailureListener { exception ->
                    Log.d(TAG, "[STEP 1 FAILURE] Location Services disabled: ${exception.javaClass.name} - ${exception.message}")
                    if (exception is ResolvableApiException && act != null) {
                        Log.d(TAG, "[STEP 1] ResolvableApiException caught. Attempting startResolutionForResult...")
                        currentState = RequestState.WAITING_FOR_USER_ACTION
                        try {
                            exception.startResolutionForResult(
                                act,
                                REQUEST_CODE_LOCATION_SETTINGS
                            )
                            Log.d(TAG, "[SUCCESS] startResolutionForResult launched successfully")
                        } catch (e: Exception) {
                            Log.e(TAG, "[EXCEPTION] SettingsClient startResolutionForResult threw exception", e)
                            showLocationServicesDialog(act)
                        }
                    } else {
                        Log.d(TAG, "[STEP 1] Exception is not ResolvableApiException -> Presenting Location Services dialog")
                        if (act != null) {
                            showLocationServicesDialog(act)
                        } else {
                            sendFailure(Constants.FAIL_LOCATION_SERVICE_DISABLED)
                        }
                    }
                }
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception in checkGpsFirstThenPermissions", e)
            sendFailure(Constants.FAIL_UNKNOWN)
        }
    }

    // MANDATORY STEP 2: Check Location Permission SECOND
    private fun processPermissionStep() {
        Log.d(TAG, "[STEP 2] Checking Location Permission...")
        currentState = RequestState.CHECKING_PERMISSION
        val permissionGranted = hasPermission()
        Log.d(TAG, "[INFO] Permission granted status: $permissionGranted")

        if (permissionGranted) {
            Log.d(TAG, "[STEP 2 SUCCESS] Permission granted -> Proceeding to STEP 3 (Fetch Fresh Location)")
            requestFreshLocation()
        } else {
            val act = activity
            if (act != null && isPermissionPermanentlyDenied(act)) {
                Log.d(TAG, "[STEP 2] Permission is permanently denied -> Presenting explanation dialog before opening Settings")
                showPermissionExplanationDialog(act)
            } else {
                Log.d(TAG, "[STEP 2] Permission NOT granted -> Requesting runtime permission via native dialog")
                currentState = RequestState.WAITING_FOR_USER_ACTION
                markPermissionRequested()
                requestLocationPermission()
            }
        }
    }

    private fun isPermissionPermanentlyDenied(act: Activity): Boolean {
        val ctx = context ?: return false
        val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val requestedBefore = prefs.getBoolean(KEY_PERMISSION_REQUESTED_BEFORE, false)

        if (!requestedBefore) {
            Log.d(TAG, "[INFO] Permission has never been requested before.")
            return false
        }

        val fineRationale = ActivityCompat.shouldShowRequestPermissionRationale(
            act,
            Manifest.permission.ACCESS_FINE_LOCATION
        )
        val coarseRationale = ActivityCompat.shouldShowRequestPermissionRationale(
            act,
            Manifest.permission.ACCESS_COARSE_LOCATION
        )

        val isPermanentlyDenied = !fineRationale && !coarseRationale
        Log.d(TAG, "[INFO] isPermissionPermanentlyDenied check: $isPermanentlyDenied (fineRationale=$fineRationale, coarseRationale=$coarseRationale)")
        return isPermanentlyDenied
    }

    private fun markPermissionRequested() {
        try {
            context?.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                ?.edit()
                ?.putBoolean(KEY_PERMISSION_REQUESTED_BEFORE, true)
                ?.apply()
            Log.d(TAG, "[STEP] Marked permission as requested before in SharedPreferences")
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception marking permission requested in SharedPreferences", e)
        }
    }

    private fun showPermissionExplanationDialog(act: Activity) {
        if (act.isFinishing || act.isDestroyed) return
        currentState = RequestState.WAITING_FOR_USER_ACTION

        handler.post {
            dismissActiveDialog()
            try {
                val builder = AlertDialog.Builder(act)
                    .setTitle("Location Permission Required")
                    .setMessage("Location permission is required to continue. Please enable it from Settings.")
                    .setCancelable(false)
                    .setPositiveButton("Open Settings") { dialog, _ ->
                        dialog.dismiss()
                        activeDialog = null
                        openAppSettings()
                    }
                    .setNegativeButton("Cancel") { dialog, _ ->
                        dialog.dismiss()
                        activeDialog = null
                        sendFailure(Constants.FAIL_PERMISSION_DENIED_FOREVER)
                    }

                val dialog = builder.create()
                activeDialog = dialog
                dialog.show()
                Log.d(TAG, "[STEP] Native permission explanation dialog presented")
            } catch (e: Exception) {
                Log.e(TAG, "[EXCEPTION] Exception showing permission explanation dialog", e)
                sendFailure(Constants.FAIL_PERMISSION_DENIED_FOREVER)
            }
        }
    }

    private fun showLocationServicesDialog(act: Activity) {
        if (act.isFinishing || act.isDestroyed) return
        currentState = RequestState.WAITING_FOR_USER_ACTION

        handler.post {
            dismissActiveDialog()
            try {
                val builder = AlertDialog.Builder(act)
                    .setTitle("Location Services Disabled")
                    .setMessage("Please enable Location Services to continue.")
                    .setCancelable(false)
                    .setPositiveButton("Open Settings") { dialog, _ ->
                        dialog.dismiss()
                        activeDialog = null
                        openLocationSourceSettings()
                    }
                    .setNegativeButton("Cancel") { dialog, _ ->
                        dialog.dismiss()
                        activeDialog = null
                        sendFailure(Constants.FAIL_LOCATION_SERVICE_DISABLED)
                    }

                val dialog = builder.create()
                activeDialog = dialog
                dialog.show()
                Log.d(TAG, "[STEP] Native Location Services dialog presented")
            } catch (e: Exception) {
                Log.e(TAG, "[EXCEPTION] Exception showing Location Services dialog", e)
                sendFailure(Constants.FAIL_LOCATION_SERVICE_DISABLED)
            }
        }
    }

    private fun dismissActiveDialog() {
        try {
            activeDialog?.let {
                if (it.isShowing) {
                    it.dismiss()
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception dismissing active dialog", e)
        }
        activeDialog = null
    }

    private fun openAppSettings() {
        Log.d(TAG, "[STEP] openAppSettings called")
        val act = activity
        if (act == null) {
            Log.e(TAG, "[ERROR] Activity is null in openAppSettings")
            sendFailure(Constants.FAIL_PERMISSION_DENIED_FOREVER)
            return
        }

        if (isWaitingForSettingsReturn) {
            Log.d(TAG, "[STEP] Already waiting for settings return. Skipping duplicate intent launch.")
            return
        }

        isWaitingForSettingsReturn = true
        currentState = RequestState.WAITING_FOR_SETTINGS_RETURN
        try {
            Log.d(TAG, "[STEP] Launching Application Details Settings intent...")
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", act.packageName, null)
            )
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            act.startActivity(intent)
            Log.d(TAG, "[SUCCESS] Application Details Settings intent launched successfully")
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception starting openAppSettings Intent", e)
            isWaitingForSettingsReturn = false
            sendFailure(Constants.FAIL_PERMISSION_DENIED_FOREVER)
        }
    }

    private fun openLocationSourceSettings() {
        Log.d(TAG, "[STEP] openLocationSourceSettings called")
        val act = activity
        if (act == null) {
            Log.e(TAG, "[ERROR] Activity is null in openLocationSourceSettings")
            sendFailure(Constants.FAIL_LOCATION_SERVICE_DISABLED)
            return
        }

        isWaitingForSettingsReturn = true
        currentState = RequestState.WAITING_FOR_SETTINGS_RETURN
        try {
            Log.d(TAG, "[STEP] Starting intent Settings.ACTION_LOCATION_SOURCE_SETTINGS")
            val intent = Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
            act.startActivity(intent)
            Log.d(TAG, "[SUCCESS] Location Settings intent started")
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception starting openLocationSourceSettings Intent", e)
            isWaitingForSettingsReturn = false
            sendFailure(Constants.FAIL_LOCATION_SERVICE_DISABLED)
        }
    }

    private fun startTimeout(timeoutMs: Long) {
        cancelTimeout()
        val runnable = Runnable {
            Log.d(TAG, "[TIMEOUT] Location request timed out after ${timeoutMs}ms")
            sendFailure(Constants.FAIL_TIMEOUT)
        }
        timeoutRunnable = runnable
        handler.postDelayed(runnable, timeoutMs)
    }

    private fun cancelTimeout() {
        timeoutRunnable?.let {
            handler.removeCallbacks(it)
            Log.d(TAG, "[STEP] Timeout timer cancelled")
        }
        timeoutRunnable = null
    }

    private fun hasPermission(): Boolean {
        val ctx = context ?: run {
            Log.d(TAG, "[INFO] Context is null inside hasPermission()")
            return false
        }
        val fineGranted = ContextCompat.checkSelfPermission(
            ctx,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED

        val coarseGranted = ContextCompat.checkSelfPermission(
            ctx,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED

        Log.d(TAG, "[INFO] fineGranted: $fineGranted, coarseGranted: $coarseGranted")
        return fineGranted || coarseGranted
    }

    private fun requestLocationPermission() {
        Log.d(TAG, "[STEP] requestLocationPermission called")
        val act = activity

        if (act == null) {
            Log.e(TAG, "[ERROR] Activity is null in requestLocationPermission! Returning failure 'unknown'")
            sendFailure(Constants.FAIL_UNKNOWN)
            return
        }

        Log.d(TAG, "[INFO] Requesting permission via ActivityCompat.requestPermissions on Activity: ${act.javaClass.name}")

        val permissions = arrayOf(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_COARSE_LOCATION
        )

        try {
            ActivityCompat.requestPermissions(act, permissions, REQUEST_CODE_PERMISSION)
            Log.d(TAG, "[SUCCESS] ActivityCompat.requestPermissions called successfully")
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception calling ActivityCompat.requestPermissions", e)
            sendFailure(Constants.FAIL_UNKNOWN)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ): Boolean {
        if (requestCode != REQUEST_CODE_PERMISSION) {
            return false
        }

        Log.d(TAG, "[STEP] onRequestPermissionsResult received for requestCode $requestCode")
        val isGranted = grantResults.isNotEmpty() && grantResults.any { it == PackageManager.PERMISSION_GRANTED }
        Log.d(TAG, "[INFO] Permission granted in callback: $isGranted")

        if (isGranted) {
            Log.d(TAG, "[STEP 2 SUCCESS] Permission granted in dialog -> Proceeding to STEP 3 (Fetch Fresh Location)")
            requestFreshLocation()
        } else {
            val act = activity
            if (act != null) {
                val fineRationale = ActivityCompat.shouldShowRequestPermissionRationale(
                    act,
                    Manifest.permission.ACCESS_FINE_LOCATION
                )
                val coarseRationale = ActivityCompat.shouldShowRequestPermissionRationale(
                    act,
                    Manifest.permission.ACCESS_COARSE_LOCATION
                )
                Log.d(TAG, "[INFO] Rationale status - fineRationale: $fineRationale, coarseRationale: $coarseRationale")

                if (!fineRationale && !coarseRationale) {
                    Log.d(TAG, "[STEP 2] Permission denied permanently -> Presenting explanation dialog before Settings")
                    showPermissionExplanationDialog(act)
                } else {
                    Log.d(TAG, "[STEP 2] Permission denied by user (can be asked again)")
                    sendFailure(Constants.FAIL_PERMISSION_DENIED)
                }
            } else {
                Log.d(TAG, "[STEP 2] Activity is null during rationale check -> Returning permissionDenied")
                sendFailure(Constants.FAIL_PERMISSION_DENIED)
            }
        }
        return true
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        Log.d(TAG, "[STEP] onActivityResult called with requestCode: $requestCode, resultCode: $resultCode")
        if (requestCode == REQUEST_CODE_LOCATION_SETTINGS) {
            if (resultCode == Activity.RESULT_OK) {
                Log.d(TAG, "[STEP 1 SUCCESS] Location Settings resolution result OK -> Proceeding to STEP 2 (Permission check)")
                processPermissionStep()
            } else {
                Log.d(TAG, "[STEP 1 FAILURE] Location Settings resolution result CANCELLED/FAILED -> Returning locationServiceDisabled")
                sendFailure(Constants.FAIL_LOCATION_SERVICE_DISABLED)
            }
            return true
        }
        return false
    }

    // MANDATORY STEP 3: Fetch Fresh High Accuracy Location THIRD
    @SuppressLint("MissingPermission")
    private fun requestFreshLocation() {
        Log.d(TAG, "[STEP 3] requestFreshLocation called -> Acquiring fresh high accuracy fix...")
        currentState = RequestState.GETTING_FRESH_LOCATION
        val ctx = context ?: activity ?: run {
            Log.e(TAG, "[ERROR] Context and Activity are null in requestFreshLocation")
            sendFailure(Constants.FAIL_UNKNOWN)
            return
        }

        if (!hasPermission()) {
            Log.e(TAG, "[ERROR] Permission check failed inside requestFreshLocation")
            sendFailure(Constants.FAIL_PERMISSION_DENIED)
            return
        }

        try {
            val client = fusedLocationClient ?: LocationServices.getFusedLocationProviderClient(ctx).also {
                fusedLocationClient = it
            }

            cancellationTokenSource?.cancel()
            val tokenSource = CancellationTokenSource()
            cancellationTokenSource = tokenSource

            Log.d(TAG, "[STEP 3] Calling FusedLocationProviderClient.getCurrentLocation...")
            client.getCurrentLocation(Priority.PRIORITY_HIGH_ACCURACY, tokenSource.token)
                .addOnSuccessListener { location ->
                    if (location != null) {
                        Log.d(TAG, "[SUCCESS] Location retrieved: Lat=${location.latitude}, Lng=${location.longitude}, Acc=${location.accuracy}")
                        sendSuccess(location.latitude, location.longitude, location.accuracy.toDouble())
                    } else {
                        Log.d(TAG, "[WARNING] getCurrentLocation returned null. Triggering fallback location updates...")
                        requestLocationUpdatesFallback(client)
                    }
                }
                .addOnFailureListener { e ->
                    Log.e(TAG, "[EXCEPTION] FusedLocationProviderClient getCurrentLocation failed", e)
                    requestLocationUpdatesFallback(client)
                }
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception in requestFreshLocation", e)
            sendFailure(Constants.FAIL_UNKNOWN)
        }
    }

    @SuppressLint("MissingPermission")
    private fun requestLocationUpdatesFallback(client: FusedLocationProviderClient) {
        Log.d(TAG, "[STEP 3] requestLocationUpdatesFallback called")
        try {
            val request = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, 1000L)
                .setMaxUpdates(1)
                .build()

            val callback = object : LocationCallback() {
                override fun onLocationResult(result: GmsLocationResult) {
                    val loc = result.lastLocation
                    if (loc != null) {
                        Log.d(TAG, "[SUCCESS] Fallback location retrieved: Lat=${loc.latitude}, Lng=${loc.longitude}, Acc=${loc.accuracy}")
                        sendSuccess(loc.latitude, loc.longitude, loc.accuracy.toDouble())
                    } else {
                        Log.e(TAG, "[ERROR] Fallback location returned null lastLocation")
                        sendFailure(Constants.FAIL_LOCATION_UNAVAILABLE)
                    }
                }
            }

            locationCallback = callback
            Log.d(TAG, "[STEP 3] Registering client.requestLocationUpdates...")
            client.requestLocationUpdates(request, callback, Looper.getMainLooper())
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception in requestLocationUpdatesFallback", e)
            sendFailure(Constants.FAIL_LOCATION_UNAVAILABLE)
        }
    }

    private fun cleanupLocationRequests() {
        Log.d(TAG, "[STEP] cleanupLocationRequests called")
        cancelTimeout()
        cancellationTokenSource?.cancel()
        cancellationTokenSource = null
        locationCallback?.let {
            try {
                fusedLocationClient?.removeLocationUpdates(it)
                Log.d(TAG, "[STEP] Location updates callback removed")
            } catch (e: Exception) {
                Log.e(TAG, "[EXCEPTION] Exception removing location updates", e)
            }
        }
        locationCallback = null
    }

    private fun sendSuccess(latitude: Double, longitude: Double, accuracy: Double) {
        completeRequest(true, latitude, longitude, accuracy, null)
    }

    private fun sendFailure(reason: String) {
        completeRequest(false, null, null, null, reason)
    }

    @Synchronized
    private fun completeRequest(success: Boolean, latitude: Double?, longitude: Double?, accuracy: Double?, failure: String?) {
        if (currentState == RequestState.IDLE && pendingResult == null) {
            return
        }

        Log.d(TAG, "[STATE MACHINE] Completing request. Transitioning from $currentState -> COMPLETED (success=$success, failure=$failure)")
        currentState = RequestState.COMPLETED

        cancelTimeout()
        dismissActiveDialog()
        cleanupLocationRequests()

        val res = pendingResult
        pendingResult = null
        isWaitingForSettingsReturn = false

        currentState = RequestState.IDLE

        res?.let {
            try {
                it.success(
                    mapOf(
                        Constants.KEY_SUCCESS to success,
                        Constants.KEY_LATITUDE to latitude,
                        Constants.KEY_LONGITUDE to longitude,
                        Constants.KEY_ACCURACY to accuracy,
                        Constants.KEY_FAILURE to failure
                    )
                )
                Log.d(TAG, "[STATE MACHINE] Result delivered to Flutter. Reset state to IDLE.")
            } catch (e: Exception) {
                Log.e(TAG, "[EXCEPTION] Exception delivering result to Flutter", e)
            }
        }
    }

    override fun onActivityResumed(act: Activity) {
        Log.d(TAG, "[STEP] onActivityResumed called for Activity: ${act.javaClass.name}")
        if (act == activity && pendingResult != null && isWaitingForSettingsReturn) {
            Log.d(TAG, "[STEP] Resumed from Settings while pendingResult is active -> Re-evaluating STEP 1 (GPS) then STEP 2 (Permissions)")
            isWaitingForSettingsReturn = false
            checkGpsFirstThenPermissions()
        }
    }

    override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {}
    override fun onActivityStarted(activity: Activity) {}
    override fun onActivityPaused(activity: Activity) {}
    override fun onActivityStopped(activity: Activity) {}
    override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {}
    override fun onActivityDestroyed(act: Activity) {
        Log.d(TAG, "[STEP] onActivityDestroyed called for Activity: ${act.javaClass.name}")
        if (act == activity) {
            completeRequest(false, null, null, null, Constants.FAIL_UNKNOWN)
        }
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        Log.d(TAG, "[STEP] onAttachedToActivity called")
        activityBinding = binding
        activity = binding.activity

        Log.d(TAG, "[INFO] Activity attached: ${activity?.javaClass?.name}")
        binding.addActivityResultListener(this)
        binding.addRequestPermissionsResultListener(this)

        try {
            binding.activity.application.registerActivityLifecycleCallbacks(this)
            Log.d(TAG, "[SUCCESS] Registered ActivityLifecycleCallbacks & RequestPermissionsResultListener")
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception registering ActivityLifecycleCallbacks", e)
        }
    }

    override fun onDetachedFromActivity() {
        Log.d(TAG, "[STEP] onDetachedFromActivity called")
        try {
            completeRequest(false, null, null, null, Constants.FAIL_UNKNOWN)
            activity?.application?.unregisterActivityLifecycleCallbacks(this)
            activityBinding?.removeActivityResultListener(this)
            activityBinding?.removeRequestPermissionsResultListener(this)
        } catch (e: Exception) {
            Log.e(TAG, "[EXCEPTION] Exception in onDetachedFromActivity", e)
        }
        activity = null
        activityBinding = null
    }

    override fun onDetachedFromActivityForConfigChanges() {
        Log.d(TAG, "[STEP] onDetachedFromActivityForConfigChanges called")
        onDetachedFromActivity()
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        Log.d(TAG, "[STEP] onReattachedToActivityForConfigChanges called")
        onAttachedToActivity(binding)
    }
}