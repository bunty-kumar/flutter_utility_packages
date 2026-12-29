import Flutter
import UIKit
import CoreLocation

public class NativeLocationManagerPlugin: NSObject, FlutterPlugin, CLLocationManagerDelegate {

    private static let methodChannelName = "com.bunty.native_location_manager/methods"
    private static let userDefaultsPermissionPromptedKey = "native_location_permission_prompted"
    private static let maxLocationUnknownRetries = 3

    private enum RequestState {
        case idle
        case checkingLocationServices
        case checkingPermission
        case waitingForUserAction
        case waitingForSettingsReturn
        case gettingFreshLocation
        case completed
    }

    private let lock = NSLock()
    private var currentState: RequestState = .idle

    private var locationManager: CLLocationManager?
    private var pendingResult: FlutterResult?
    private var isRequestingAuthorization = false
    private var isWaitingForSettingsReturn = false
    private var isShowingAlert = false
    private var locationUnknownRetryCount = 0
    private var timeoutTimer: Timer?

    public static func register(with registrar: FlutterPluginRegistrar) {
        NSLog("[NativeLocationManager] [STEP] register(with:) called")
        let channel = FlutterMethodChannel(name: methodChannelName, binaryMessenger: registrar.messenger())
        let instance = NativeLocationManagerPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    override init() {
        super.init()
        NSLog("[NativeLocationManager] [STEP] Plugin init() starting")
        locationManager = CLLocationManager()
        locationManager?.delegate = self
        locationManager?.desiredAccuracy = kCLLocationAccuracyBest

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        NSLog("[NativeLocationManager] [STEP] Plugin init() completed. Registered UIApplication.didBecomeActiveNotification observer.")
    }

    deinit {
        NSLog("[NativeLocationManager] [STEP] deinit called")
        NotificationCenter.default.removeObserver(self)
        completeRequest(success: false, failure: "unknown")
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        NSLog("[NativeLocationManager] [STEP] handle() called with method: %@", call.method)
        switch call.method {
        case "ensureLocation":
            handleEnsureLocation(call: call, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func handleEnsureLocation(call: FlutterMethodCall, result: @escaping FlutterResult) {
        lock.lock()
        if currentState != .idle || pendingResult != nil {
            lock.unlock()
            NSLog("[NativeLocationManager] [WARNING] Request active (%@). Rejecting concurrent call with 'cancelled'", String(describing: currentState))
            sendResult([
                "success": false,
                "latitude": NSNull(),
                "longitude": NSNull(),
                "accuracy": NSNull(),
                "failure": "cancelled"
            ], result: result)
            return
        }

        pendingResult = result
        currentState = .checkingLocationServices
        lock.unlock()

        locationUnknownRetryCount = 0
        NSLog("[NativeLocationManager] [STEP] pendingResult created successfully")

        let timeoutSeconds: TimeInterval
        if let args = call.arguments as? [String: Any], let timeoutMs = args["timeout"] as? NSNumber {
            timeoutSeconds = Double(timeoutMs.doubleValue) / 1000.0
        } else {
            timeoutSeconds = 15.0
        }

        NSLog("[NativeLocationManager] [STEP] Starting timeout timer for %f seconds", timeoutSeconds)
        startTimeout(seconds: timeoutSeconds)

        // MANDATORY SEQUENCE: Step 1 (Check Location Services FIRST)
        evaluateAndProcessLocation()
    }

    // MANDATORY STEP 1: Check System-wide Location Services FIRST
    private func evaluateAndProcessLocation() {
        NSLog("[NativeLocationManager] [STEP 1] Checking System-wide Location Services first...")
        currentState = .checkingLocationServices
        let servicesEnabled = CLLocationManager.locationServicesEnabled()
        NSLog("[NativeLocationManager] [INFO] CLLocationManager.locationServicesEnabled(): %d", servicesEnabled)

        guard servicesEnabled else {
            NSLog("[NativeLocationManager] [STEP 1 FAILURE] Location Services disabled -> Presenting native instruction alert")
            presentLocationServicesDisabledAlert()
            return
        }

        NSLog("[NativeLocationManager] [STEP 1 SUCCESS] Location Services enabled -> Proceeding to STEP 2 (Permission check)")
        processPermissionStep()
    }

    // MANDATORY STEP 2: Check App-specific Location Permission SECOND
    private func processPermissionStep() {
        NSLog("[NativeLocationManager] [STEP 2] Checking App-specific Authorization Status...")
        currentState = .checkingPermission
        let status: CLAuthorizationStatus
        if #available(iOS 14.0, *) {
            status = locationManager?.authorizationStatus ?? .notDetermined
        } else {
            status = CLLocationManager.authorizationStatus()
        }

        NSLog("[NativeLocationManager] [INFO] Current CLAuthorizationStatus rawValue: %d", status.rawValue)

        switch status {
        case .notDetermined:
            if Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription") == nil {
                NSLog("[NativeLocationManager] [CRITICAL ERROR] NSLocationWhenInUseUsageDescription is MISSING in host Info.plist! iOS will silently ignore requestWhenInUseAuthorization().")
            }

            NSLog("[NativeLocationManager] [STEP 2] Status is .notDetermined -> Calling locationManager.requestWhenInUseAuthorization()")
            isRequestingAuthorization = true
            currentState = .waitingForUserAction

            DispatchQueue.main.async { [weak self] in
                self?.locationManager?.requestWhenInUseAuthorization()
            }

        case .denied, .restricted:
            let promptedBefore = UserDefaults.standard.bool(forKey: NativeLocationManagerPlugin.userDefaultsPermissionPromptedKey)
            NSLog("[NativeLocationManager] [STEP 2] Status is .denied / .restricted (promptedBefore: %d)", promptedBefore)
            if promptedBefore {
                NSLog("[NativeLocationManager] [STEP 2] Permission was denied before -> Presenting permission explanation dialog before Settings")
                presentPermissionDeniedForeverAlert()
            } else {
                NSLog("[NativeLocationManager] [STEP 2] First denial or restriction -> Returning failure 'permissionDenied'")
                sendFailure("permissionDenied")
            }

        case .authorizedWhenInUse, .authorizedAlways:
            NSLog("[NativeLocationManager] [STEP 2 SUCCESS] Status is authorized -> Proceeding to STEP 3 (Fetch Fresh Location)")
            requestFreshLocation()

        @unknown default:
            NSLog("[NativeLocationManager] [ERROR] Unknown authorization status encountered")
            sendFailure("unknown")
        }
    }

    private func dismissPresentedModalsSync() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let topVC = self.getTopViewController() else { return }
            if topVC.presentedViewController != nil {
                topVC.dismiss(animated: false, completion: nil)
            }
        }
    }

    // MARK: - Native Dialogs

    private func presentLocationServicesDisabledAlert() {
        if isShowingAlert { return }
        currentState = .waitingForUserAction

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            guard let topVC = self.getTopViewController() else {
                NSLog("[NativeLocationManager] [ERROR] Could not retrieve topViewController for alert presentation")
                self.sendFailure("locationServiceDisabled")
                return
            }

            self.isShowingAlert = true

            let message = """
            Location Services are currently turned off on your iPhone.

            To continue:
            1. Open the Settings app.
            2. Go to Privacy & Security.
            3. Tap Location Services.
            4. Turn ON Location Services.
            5. Return to this app.

            The app will automatically continue once Location Services are enabled.
            """

            let alert = UIAlertController(
                title: "Location Services Disabled",
                message: message,
                preferredStyle: .alert
            )

            let openSettingsAction = UIAlertAction(title: "Open Settings", style: .default) { [weak self] _ in
                self?.isShowingAlert = false
                self?.openAppSettings()
            }

            let cancelAction = UIAlertAction(title: "Cancel", style: .cancel) { [weak self] _ in
                self?.isShowingAlert = false
                self?.sendFailure("locationServiceDisabled")
            }

            alert.addAction(openSettingsAction)
            alert.addAction(cancelAction)

            topVC.present(alert, animated: true, completion: nil)
        }
    }

    private func presentPermissionDeniedForeverAlert() {
        if isShowingAlert { return }
        currentState = .waitingForUserAction

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            guard let topVC = self.getTopViewController() else {
                NSLog("[NativeLocationManager] [ERROR] Could not retrieve topViewController for alert presentation")
                self.sendFailure("permissionDeniedForever")
                return
            }

            self.isShowingAlert = true

            let alert = UIAlertController(
                title: "Location Permission Required",
                message: "Location permission is required to continue. Please enable it from Settings.",
                preferredStyle: .alert
            )

            let openSettingsAction = UIAlertAction(title: "Open Settings", style: .default) { [weak self] _ in
                self?.isShowingAlert = false
                self?.openAppSettings()
            }

            let cancelAction = UIAlertAction(title: "Cancel", style: .cancel) { [weak self] _ in
                self?.isShowingAlert = false
                self?.sendFailure("permissionDeniedForever")
            }

            alert.addAction(openSettingsAction)
            alert.addAction(cancelAction)

            topVC.present(alert, animated: true, completion: nil)
        }
    }

    // MARK: - App Settings Redirection

    private func openAppSettings() {
        NSLog("[NativeLocationManager] [STEP] openAppSettings called (isWaitingForSettingsReturn: %d)", isWaitingForSettingsReturn)
        guard let settingsUrl = URL(string: UIApplication.openSettingsURLString),
              UIApplication.shared.canOpenURL(settingsUrl) else {
            NSLog("[NativeLocationManager] [ERROR] Cannot open UIApplication.openSettingsURLString")
            sendFailure("permissionDeniedForever")
            return
        }

        if isWaitingForSettingsReturn {
            NSLog("[NativeLocationManager] [STEP] Already waiting for settings return. Skipping duplicate launch.")
            return
        }

        isWaitingForSettingsReturn = true
        currentState = .waitingForSettingsReturn
        NSLog("[NativeLocationManager] [STEP] Opening UIApplication.openSettingsURLString...")
        UIApplication.shared.open(settingsUrl, options: [:]) { [weak self] success in
            NSLog("[NativeLocationManager] [STEP] UIApplication.shared.open completion result: %d", success)
            if !success {
                self?.isWaitingForSettingsReturn = false
                self?.sendFailure("permissionDeniedForever")
            }
        }
    }

    private func getTopViewController(controller: UIViewController? = nil) -> UIViewController? {
        let rootVC = controller ?? UIApplication.shared.windows.first(where: { $0.isKeyWindow })?.rootViewController
        if let nav = rootVC as? UINavigationController {
            return getTopViewController(controller: nav.visibleViewController)
        }
        if let tab = rootVC as? UITabBarController {
            if let selected = tab.selectedViewController {
                return getTopViewController(controller: selected)
            }
        }
        if let presented = rootVC?.presentedViewController {
            return getTopViewController(controller: presented)
        }
        return rootVC
    }

    // MANDATORY STEP 3: Fetch Fresh High Accuracy Location THIRD
    private func requestFreshLocation() {
        NSLog("[NativeLocationManager] [STEP 3] requestFreshLocation called -> Calling locationManager.requestLocation()")
        currentState = .gettingFreshLocation
        locationManager?.requestLocation()
    }

    // MARK: - CLLocationManagerDelegate

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status: CLAuthorizationStatus
        if #available(iOS 14.0, *) {
            status = manager.authorizationStatus
        } else {
            status = CLLocationManager.authorizationStatus()
        }

        NSLog("[NativeLocationManager] [DELEGATE] locationManagerDidChangeAuthorization called with status rawValue: %d", status.rawValue)
        handleAuthorizationChange(status)
    }

    public func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        NSLog("[NativeLocationManager] [DELEGATE] locationManager(_:didChangeAuthorization:) called with status rawValue: %d", status.rawValue)
        handleAuthorizationChange(status)
    }

    private func handleAuthorizationChange(_ status: CLAuthorizationStatus) {
        NSLog("[NativeLocationManager] [STEP] handleAuthorizationChange called with status rawValue: %d (pendingResult != nil: %d, isRequestingAuth: %d, isWaitingForSettings: %d)", status.rawValue, pendingResult != nil, isRequestingAuthorization, isWaitingForSettingsReturn)
        guard pendingResult != nil else {
            NSLog("[NativeLocationManager] [INFO] pendingResult is null in handleAuthorizationChange. Ignoring update.")
            return
        }

        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            if isWaitingForSettingsReturn {
                NSLog("[NativeLocationManager] [INFO] Currently waiting for settings return. Deferring location request to handleAppDidBecomeActive.")
                return
            }
            isRequestingAuthorization = false
            requestFreshLocation()

        case .denied, .restricted:
            if isRequestingAuthorization {
                isRequestingAuthorization = false
                UserDefaults.standard.set(true, forKey: NativeLocationManagerPlugin.userDefaultsPermissionPromptedKey)
                sendFailure("permissionDenied")
            } else if isWaitingForSettingsReturn {
                // Defer to handleAppDidBecomeActive to process return state cleanly
            }

        case .notDetermined:
            NSLog("[NativeLocationManager] [INFO] Delegate received .notDetermined -> Waiting for user interaction")

        @unknown default:
            break
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        NSLog("[NativeLocationManager] [DELEGATE] didUpdateLocations received %d locations", locations.count)
        guard let location = locations.last else {
            NSLog("[NativeLocationManager] [ERROR] locations array was empty in didUpdateLocations")
            sendFailure("locationUnavailable")
            return
        }

        NSLog("[NativeLocationManager] [SUCCESS] Location fix acquired: Lat=%f, Lng=%f, Acc=%f", location.coordinate.latitude, location.coordinate.longitude, location.horizontalAccuracy)
        sendSuccess(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            accuracy: location.horizontalAccuracy
        )
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        NSLog("[NativeLocationManager] [DELEGATE] didFailWithError received error: %@", error.localizedDescription)
        if let clErr = error as? CLError {
            NSLog("[NativeLocationManager] [DELEGATE] CLError code: %d", clErr.code.rawValue)
            switch clErr.code {
            case .denied:
                sendFailure("permissionDenied")

            case .locationUnknown:
                if locationUnknownRetryCount < NativeLocationManagerPlugin.maxLocationUnknownRetries {
                    locationUnknownRetryCount += 1
                    NSLog("[NativeLocationManager] [DELEGATE] CLError.locationUnknown (code 0) is a transient state. Retrying location request (%d/%d) in 1 second...", locationUnknownRetryCount, NativeLocationManagerPlugin.maxLocationUnknownRetries)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                        self?.requestFreshLocation()
                    }
                } else {
                    NSLog("[NativeLocationManager] [ERROR] Reached max retries for CLError.locationUnknown. Sending locationUnavailable.")
                    sendFailure("locationUnavailable")
                }

            default:
                sendFailure("locationUnavailable")
            }
        } else {
            sendFailure("locationUnavailable")
        }
    }

    // MARK: - App Active Resume Handler

    @objc private func handleAppDidBecomeActive() {
        NSLog("[NativeLocationManager] [LIFECYCLE] handleAppDidBecomeActive called (pendingResult != nil: %d, isWaitingForSettings: %d)", pendingResult != nil, isWaitingForSettingsReturn)
        guard pendingResult != nil else { return }

        if isWaitingForSettingsReturn {
            NSLog("[NativeLocationManager] [STEP] Resumed from Settings -> Re-evaluating status")
            isWaitingForSettingsReturn = false
            locationUnknownRetryCount = 0

            let servicesEnabled = CLLocationManager.locationServicesEnabled()
            guard servicesEnabled else {
                NSLog("[NativeLocationManager] [SETTINGS RETURN] Location Services still OFF -> Returning locationServiceDisabled")
                sendFailure("locationServiceDisabled")
                return
            }

            let status: CLAuthorizationStatus
            if #available(iOS 14.0, *) {
                status = locationManager?.authorizationStatus ?? .notDetermined
            } else {
                status = CLLocationManager.authorizationStatus()
            }

            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                NSLog("[NativeLocationManager] [SETTINGS RETURN] Permission granted in Settings -> Fetching location")
                requestFreshLocation()
            case .denied, .restricted:
                NSLog("[NativeLocationManager] [SETTINGS RETURN] Permission still denied/restricted -> Returning permissionDeniedForever")
                sendFailure("permissionDeniedForever")
            case .notDetermined:
                processPermissionStep()
            @unknown default:
                sendFailure("unknown")
            }
        }
    }

    // MARK: - Timeout & Response Helpers

    private func startTimeout(seconds: TimeInterval) {
        cancelTimeout()
        NSLog("[NativeLocationManager] [TIMEOUT] startTimeout scheduled for %f seconds", seconds)
        timeoutTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            NSLog("[NativeLocationManager] [TIMEOUT] Timer fired! Location request timed out.")
            self?.sendFailure("timeout")
        }
    }

    private func cancelTimeout() {
        if timeoutTimer != nil {
            NSLog("[NativeLocationManager] [TIMEOUT] cancelTimeout called")
            timeoutTimer?.invalidate()
            timeoutTimer = nil
        }
    }

    private func sendSuccess(latitude: Double, longitude: Double, accuracy: Double) {
        completeRequest(success: true, latitude: latitude, longitude: longitude, accuracy: accuracy, failure: nil)
    }

    private func sendFailure(_ reason: String) {
        completeRequest(success: false, failure: reason)
    }

    private func completeRequest(success: Bool, latitude: Double? = nil, longitude: Double? = nil, accuracy: Double? = nil, failure: String? = nil) {
        lock.lock()
        defer { lock.unlock() }

        guard currentState != .idle || pendingResult != nil else { return }

        NSLog("[NativeLocationManager] [STATE MACHINE] Completing request. Transitioning from %@ -> .completed (success: %d, failure: %@)", String(describing: currentState), success, failure ?? "none")
        currentState = .completed

        cancelTimeout()
        dismissPresentedModalsSync()
        isRequestingAuthorization = false
        isWaitingForSettingsReturn = false

        guard let result = pendingResult else {
            currentState = .idle
            return
        }

        pendingResult = nil
        currentState = .idle

        DispatchQueue.main.async {
            let response: [String: Any] = [
                "success": success,
                "latitude": latitude ?? NSNull(),
                "longitude": longitude ?? NSNull(),
                "accuracy": accuracy ?? NSNull(),
                "failure": failure ?? NSNull()
            ]
            result(response)
            NSLog("[NativeLocationManager] [STATE MACHINE] Result delivered to Flutter. Reset state to .idle.")
        }
    }

    private func sendResult(_ map: [String: Any], result: FlutterResult) {
        result(map)
    }
}
