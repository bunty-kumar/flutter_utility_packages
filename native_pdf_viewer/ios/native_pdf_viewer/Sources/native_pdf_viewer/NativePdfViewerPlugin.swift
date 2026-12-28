// import Flutter
// import UIKit
//
// public class NativePdfViewerPlugin: NSObject, FlutterPlugin {
//   public static func register(with registrar: FlutterPluginRegistrar) {
//     let channel = FlutterMethodChannel(name: "native_pdf_viewer", binaryMessenger: registrar.messenger())
//     let instance = NativePdfViewerPlugin()
//     registrar.addMethodCallDelegate(instance, channel: channel)
//   }
//
//   public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
//     switch call.method {
//     case "getPlatformVersion":
//       result("iOS " + UIDevice.current.systemVersion)
//     default:
//       result(FlutterMethodNotImplemented)
//     }
//   }
// }

import Flutter
import UIKit

@objc(NativePdfViewerPlugin)
public final class NativePdfViewerPlugin:
    NSObject,
    FlutterPlugin {

    private let renderer =
        NativePdfRenderer()

    public static func register(
        with registrar: FlutterPluginRegistrar
    ) {

let channel = FlutterMethodChannel(
    name: "com.bunty.native_pdf_viewer/channel",
    binaryMessenger: registrar.messenger()
)

        let instance =
            NativePdfViewerPlugin()

        registrar.addMethodCallDelegate(
            instance,
            channel: channel
        )
    }

    public func handle(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        renderer.handle(
            call,
            result: result
        )
    }
}