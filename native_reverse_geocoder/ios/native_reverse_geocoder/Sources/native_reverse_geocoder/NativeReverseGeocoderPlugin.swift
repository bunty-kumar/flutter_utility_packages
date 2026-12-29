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
      var seen = Set<String>()
      for candidate in [name, street, subLocality, locality, adminArea, postalCode, country] {
        guard let value = candidate, !value.isEmpty else { continue }
        for rawSegment in value.split(separator: ",") {
          let segment = rawSegment.trimmingCharacters(in: .whitespacesAndNewlines)
          if segment.isEmpty || Self.isPlusCode(segment) { continue }
          let key = segment.lowercased()
          if seen.insert(key).inserted {
            parts.append(segment)
          }
        }
      }

      let formatted = parts.joined(separator: ", ")
      if formatted.isEmpty {
        DispatchQueue.main.async { result(nil) }
        return
      }

      let candidates: [[String: Any?]] = (placemarks ?? []).map { pm in
        [
          "name": pm.name,
          "areasOfInterest": pm.areasOfInterest,
          "thoroughfare": pm.thoroughfare,
          "subThoroughfare": pm.subThoroughfare,
          "subLocality": pm.subLocality,
          "locality": pm.locality,
          "subAdministrativeArea": pm.subAdministrativeArea,
          "administrativeArea": pm.administrativeArea,
          "postalCode": pm.postalCode,
          "country": pm.country,
        ]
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
        "candidates": candidates,
      ]

      DispatchQueue.main.async { result(payload) }
    }
  }

  private static func isPlusCode(_ value: String) -> Bool {
    return value.range(
      of: "^[A-Za-z0-9]{2,8}\\+[A-Za-z0-9]{2,4}$",
      options: .regularExpression
    ) != nil
  }
}
