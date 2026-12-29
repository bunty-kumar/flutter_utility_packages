import CoreLocation
import Flutter
import UIKit

public class NativeReverseGeocoderPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "native_reverse_geocoder", binaryMessenger: registrar.messenger())
    let instance = NativeReverseGeocoderPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getPlatformVersion":
      result("iOS " + UIDevice.current.systemVersion)
    case "reverseGeocode":
      guard let args = call.arguments as? [String: Any],
            let lat = args["latitude"] as? Double,
            let lng = args["longitude"] as? Double else {
        result(FlutterError(code: "INVALID_ARGS", message: "latitude and longitude are required", details: nil))
        return
      }
      let localeId = args["localeIdentifier"] as? String
      reverseGeocode(latitude: lat, longitude: lng, localeIdentifier: localeId, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func reverseGeocode(latitude: Double, longitude: Double, localeIdentifier: String?, result: @escaping FlutterResult) {
    let geocoder = CLGeocoder()
    let location = CLLocation(latitude: latitude, longitude: longitude)
    let locale = localeIdentifier.flatMap { $0.isEmpty ? nil : Locale(identifier: $0) }

    geocoder.reverseGeocodeLocation(location, preferredLocale: locale) { placemarks, error in
      if error != nil {
        DispatchQueue.main.async { result(nil) }
        return
      }

      guard let placemark = placemarks?.first else {
        DispatchQueue.main.async { result(nil) }
        return
      }

      let poi = placemark.areasOfInterest?.first?.trimmingCharacters(in: .whitespacesAndNewlines)
      let name = (poi?.isEmpty == false ? poi : placemark.name)?.trimmingCharacters(in: .whitespacesAndNewlines)
      let street = placemark.thoroughfare?.trimmingCharacters(in: .whitespacesAndNewlines)
      let subLocality = placemark.subLocality?.trimmingCharacters(in: .whitespacesAndNewlines)
      let locality = placemark.locality?.trimmingCharacters(in: .whitespacesAndNewlines)
      let adminArea = placemark.administrativeArea?.trimmingCharacters(in: .whitespacesAndNewlines)
      let postalCode = placemark.postalCode?.trimmingCharacters(in: .whitespacesAndNewlines)
      let country = placemark.country?.trimmingCharacters(in: .whitespacesAndNewlines)

      var parts: [String] = []
      for candidate in [name, street, subLocality, locality, adminArea, postalCode, country] {
        if let value = candidate, !value.isEmpty {
          let exists = parts.contains { $0.caseInsensitiveCompare(value) == .orderedSame }
          if !exists {
            parts.append(value)
          }
        }
      }

      let formatted = parts.joined(separator: ", ")
      if formatted.isEmpty {
        DispatchQueue.main.async { result(nil) }
        return
      }

      let payload: [String: Any?] = [
        "formattedAddress": formatted,
        "addressLine": formatted,
        "name": name,
        "street": street,
        "subLocality": subLocality,
        "locality": locality,
        "administrativeArea": adminArea,
        "postalCode": postalCode,
        "country": country,
      ]

      DispatchQueue.main.async { result(payload) }
    }
  }
}
