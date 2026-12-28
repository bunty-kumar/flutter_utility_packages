import Flutter
import Foundation
import PDFKit
import UIKit

final class NativePdfRenderer {

    private let queue =
        DispatchQueue(
            label:
                "com.bunty.native_pdf_viewer.renderer",
            qos: .userInitiated,
            attributes: .concurrent
        )

    private let lock = NSLock()

    private var documents:
        [String: PDFDocument] = [:]

    func handle(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        switch call.method {
        case "openDocument":
            openDocument(
                call,
                result: result
            )

        case "getPageSize":
            getPageSize(
                call,
                result: result
            )

        case "renderPage":
            renderPage(
                call,
                result: result
            )

        case "closeDocument":
            closeDocument(
                call,
                result: result
            )

        default:
            result(
                FlutterMethodNotImplemented
            )
        }
    }

    private func openDocument(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        guard
            let arguments =
                call.arguments
                    as? [String: Any],
            let filePath =
                arguments["filePath"]
                    as? String,
            !filePath.isEmpty
        else {
            result(
                FlutterError(
                    code: "INVALID_PATH",
                    message:
                        "PDF path is missing.",
                    details: nil
                )
            )
            return
        }

        queue.async {
            guard
                FileManager.default
                    .fileExists(
                        atPath: filePath
                    )
            else {
                self.postError(
                    result,
                    code: "FILE_NOT_FOUND",
                    message:
                        "PDF file does not exist."
                )
                return
            }

            let url = URL(
                fileURLWithPath: filePath
            )

            guard
                let document =
                    PDFDocument(url: url)
            else {
                self.postError(
                    result,
                    code: "OPEN_FAILED",
                    message:
                        "Unable to open PDF."
                )
                return
            }

            guard document.pageCount > 0
            else {
                self.postError(
                    result,
                    code: "EMPTY_DOCUMENT",
                    message:
                        "PDF contains no pages."
                )
                return
            }

            if document.isEncrypted &&
                document.isLocked {
                self.postError(
                    result,
                    code: "PASSWORD_REQUIRED",
                    message:
                        "Password-protected PDF is not supported."
                )
                return
            }

            let documentId =
                UUID().uuidString

            self.lock.lock()
            self.documents[documentId] =
                document
            self.lock.unlock()

            self.postSuccess(
                result,
                value: [
                    "documentId":
                        documentId,
                    "pageCount":
                        document.pageCount
                ]
            )
        }
    }

    private func getPageSize(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        guard
            let args =
                call.arguments
                    as? [String: Any],
            let documentId =
                args["documentId"]
                    as? String,
            let pageIndex =
                args["pageIndex"]
                    as? Int
        else {
            result(
                FlutterError(
                    code:
                        "INVALID_ARGUMENTS",
                    message:
                        "Missing page arguments.",
                    details: nil
                )
            )
            return
        }

        queue.async {
            guard
                let document =
                    self.getDocument(
                        documentId
                    )
            else {
                self.postError(
                    result,
                    code:
                        "DOCUMENT_CLOSED",
                    message:
                        "Document is closed."
                )
                return
            }

            guard
                pageIndex >= 0,
                pageIndex <
                    document.pageCount,
                let page =
                    document.page(
                        at: pageIndex
                    )
            else {
                self.postError(
                    result,
                    code: "INVALID_PAGE",
                    message:
                        "Invalid page index."
                )
                return
            }

            let bounds =
                page.bounds(
                    for: .mediaBox
                )

            guard
                bounds.width > 0,
                bounds.height > 0
            else {
                self.postError(
                    result,
                    code:
                        "INVALID_PAGE_SIZE",
                    message:
                        "Invalid page dimensions."
                )
                return
            }

            self.postSuccess(
                result,
                value: [
                    "width":
                        Double(bounds.width),
                    "height":
                        Double(bounds.height)
                ]
            )
        }
    }

    private func renderPage(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        guard
            let args =
                call.arguments
                    as? [String: Any],
            let documentId =
                args["documentId"]
                    as? String,
            let pageIndex =
                args["pageIndex"]
                    as? Int,
            let requestedWidth =
                args["targetWidth"]
                    as? Int
        else {
            result(
                FlutterError(
                    code:
                        "INVALID_ARGUMENTS",
                    message:
                        "Missing render arguments.",
                    details: nil
                )
            )
            return
        }

        queue.async {
            guard
                let document =
                    self.getDocument(
                        documentId
                    )
            else {
                self.postError(
                    result,
                    code:
                        "DOCUMENT_CLOSED",
                    message:
                        "Document is closed."
                )
                return
            }

            guard
                pageIndex >= 0,
                pageIndex <
                    document.pageCount,
                let page =
                    document.page(
                        at: pageIndex
                    )
            else {
                self.postError(
                    result,
                    code: "INVALID_PAGE",
                    message:
                        "Invalid page index."
                )
                return
            }

            let bounds =
                page.bounds(
                    for: .mediaBox
                )

            guard
                bounds.width > 0,
                bounds.height > 0
            else {
                self.postError(
                    result,
                    code:
                        "INVALID_PAGE_SIZE",
                    message:
                        "Invalid page dimensions."
                )
                return
            }

            let width = max(
                320,
                min(
                    requestedWidth,
                    2400
                )
            )

            let ratio =
                bounds.height /
                    bounds.width

            let height = max(
                1,
                Int(
                    (
                        CGFloat(width) *
                            ratio
                    ).rounded()
                )
            )

            let size = CGSize(
                width: width,
                height: height
            )

            let format =
                UIGraphicsImageRendererFormat()

            format.scale = 1
            format.opaque = true

            let imageRenderer =
                UIGraphicsImageRenderer(
                    size: size,
                    format: format
                )

            let image =
                imageRenderer.image {
                    context in

                    UIColor.white.setFill()

                    context.fill(
                        CGRect(
                            origin: .zero,
                            size: size
                        )
                    )

                    let cgContext =
                        context.cgContext

                    cgContext.saveGState()

                    cgContext.translateBy(
                        x: 0,
                        y: size.height
                    )

                    cgContext.scaleBy(
                        x: 1,
                        y: -1
                    )

                    let scaleX =
                        size.width /
                            bounds.width

                    let scaleY =
                        size.height /
                            bounds.height

                    cgContext.scaleBy(
                        x: scaleX,
                        y: scaleY
                    )

                    page.draw(
                        with: .mediaBox,
                        to: cgContext
                    )

                    cgContext.restoreGState()
                }

            guard
                let data =
                    image.pngData()
            else {
                self.postError(
                    result,
                    code: "ENCODE_FAILED",
                    message:
                        "Unable to encode page."
                )
                return
            }

            self.postSuccess(
                result,
                value:
                    FlutterStandardTypedData(
                        bytes: data
                    )
            )
        }
    }

    private func closeDocument(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        guard
            let args =
                call.arguments
                    as? [String: Any],
            let documentId =
                args["documentId"]
                    as? String
        else {
            result(nil)
            return
        }

        queue.async(
            flags: .barrier
        ) {
            self.lock.lock()

            self.documents.removeValue(
                forKey: documentId
            )

            self.lock.unlock()

            self.postSuccess(
                result,
                value: nil
            )
        }
    }

    private func getDocument(
        _ documentId: String
    ) -> PDFDocument? {
        lock.lock()

        defer {
            lock.unlock()
        }

        return documents[documentId]
    }

    private func postSuccess(
        _ result:
            @escaping FlutterResult,
        value: Any?
    ) {
        DispatchQueue.main.async {
            result(value)
        }
    }

    private func postError(
        _ result:
            @escaping FlutterResult,
        code: String,
        message: String
    ) {
        DispatchQueue.main.async {
            result(
                FlutterError(
                    code: code,
                    message: message,
                    details: nil
                )
            )
        }
    }
}