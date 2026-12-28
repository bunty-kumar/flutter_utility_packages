package com.bunty.native_pdf_viewer

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

class NativePdfRenderer : MethodChannel.MethodCallHandler {

    private data class DocumentHandle(
        val descriptor: ParcelFileDescriptor,
        val renderer: PdfRenderer
    )

    private val documents =
        ConcurrentHashMap<String, DocumentHandle>()

    private val executor: ExecutorService =
        Executors.newFixedThreadPool(2)

    private val mainHandler =
        Handler(Looper.getMainLooper())

    @Volatile
    private var disposed = false

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result
    ) {
        if (disposed) {
            result.error(
                "PLUGIN_DISPOSED",
                "PDF renderer is disposed.",
                null
            )
            return
        }

        when (call.method) {
            "openDocument" -> openDocument(call, result)
            "getPageSize" -> getPageSize(call, result)
            "renderPage" -> renderPage(call, result)
            "closeDocument" -> closeDocument(call, result)
            else -> result.notImplemented()
        }
    }

    private fun openDocument(
        call: MethodCall,
        result: MethodChannel.Result
    ) {
        val filePath =
            call.argument<String>("filePath")

        if (filePath.isNullOrBlank()) {
            result.error(
                "INVALID_PATH",
                "PDF path is missing.",
                null
            )
            return
        }

        executor.execute {
            try {
                val file = File(filePath)

                if (!file.exists() || !file.isFile) {
                    postError(
                        result,
                        "FILE_NOT_FOUND",
                        "PDF file does not exist."
                    )
                    return@execute
                }

                if (file.length() <= 4L) {
                    postError(
                        result,
                        "EMPTY_FILE",
                        "PDF file is empty."
                    )
                    return@execute
                }

                val descriptor =
                    ParcelFileDescriptor.open(
                        file,
                        ParcelFileDescriptor.MODE_READ_ONLY
                    )

                val pdfRenderer = try {
                    PdfRenderer(descriptor)
                } catch (error: Throwable) {
                    descriptor.close()
                    throw error
                }

                if (pdfRenderer.pageCount <= 0) {
                    pdfRenderer.close()
                    descriptor.close()

                    postError(
                        result,
                        "EMPTY_DOCUMENT",
                        "PDF contains no pages."
                    )
                    return@execute
                }

                val documentId =
                    UUID.randomUUID().toString()

                documents[documentId] =
                    DocumentHandle(
                        descriptor = descriptor,
                        renderer = pdfRenderer
                    )

                postSuccess(
                    result,
                    hashMapOf<String, Any>(
                        "documentId" to documentId,
                        "pageCount" to pdfRenderer.pageCount
                    )
                )
            } catch (error: SecurityException) {
                postError(
                    result,
                    "SECURITY_ERROR",
                    error.message ?: "Cannot access PDF."
                )
            } catch (error: Throwable) {
                postError(
                    result,
                    "OPEN_FAILED",
                    error.message ?: "Cannot open PDF."
                )
            }
        }
    }

    private fun getPageSize(
        call: MethodCall,
        result: MethodChannel.Result
    ) {
        val documentId =
            call.argument<String>("documentId")

        val pageIndex =
            call.argument<Int>("pageIndex")

        if (documentId.isNullOrBlank() ||
            pageIndex == null
        ) {
            result.error(
                "INVALID_ARGUMENTS",
                "Missing page arguments.",
                null
            )
            return
        }

        executor.execute {
            val document = documents[documentId]

            if (document == null) {
                postError(
                    result,
                    "DOCUMENT_CLOSED",
                    "Document is closed."
                )
                return@execute
            }

            synchronized(document) {
                try {
                    validatePage(
                        document.renderer,
                        pageIndex
                    )

                    document.renderer
                        .openPage(pageIndex)
                        .use { page ->
                            postSuccess(
                                result,
                                hashMapOf<String, Any>(
                                    "width" to page.width.toDouble(),
                                    "height" to page.height.toDouble()
                                )
                            )
                        }
                } catch (error: Throwable) {
                    postError(
                        result,
                        "PAGE_SIZE_FAILED",
                        error.message
                            ?: "Cannot read page size."
                    )
                }
            }
        }
    }

    private fun renderPage(
        call: MethodCall,
        result: MethodChannel.Result
    ) {
        val documentId =
            call.argument<String>("documentId")

        val pageIndex =
            call.argument<Int>("pageIndex")

        val requestedWidth =
            call.argument<Int>("targetWidth")

        if (documentId.isNullOrBlank() ||
            pageIndex == null ||
            requestedWidth == null
        ) {
            result.error(
                "INVALID_ARGUMENTS",
                "Missing render arguments.",
                null
            )
            return
        }

        executor.execute {
            val document = documents[documentId]

            if (document == null) {
                postError(
                    result,
                    "DOCUMENT_CLOSED",
                    "Document is closed."
                )
                return@execute
            }

            synchronized(document) {
                try {
                    validatePage(
                        document.renderer,
                        pageIndex
                    )

                    document.renderer
                        .openPage(pageIndex)
                        .use { page ->

                            val width =
                                requestedWidth.coerceIn(
                                    320,
                                    2400
                                )

                            val ratio =
                                page.height.toDouble() /
                                        max(
                                            1,
                                            page.width
                                        ).toDouble()

                            val height =
                                max(
                                    1,
                                    (width * ratio)
                                        .roundToInt()
                                )

                            val bitmap =
                                Bitmap.createBitmap(
                                    width,
                                    height,
                                    Bitmap.Config.ARGB_8888
                                )

                            try {
                                bitmap.eraseColor(Color.WHITE)

                                page.render(
                                    bitmap,
                                    null,
                                    null,
                                    PdfRenderer.Page
                                        .RENDER_MODE_FOR_DISPLAY
                                )

                                val output =
                                    ByteArrayOutputStream()

                                output.use { stream ->
                                    val encoded =
                                        bitmap.compress(
                                            Bitmap.CompressFormat.PNG,
                                            100,
                                            stream
                                        )

                                    if (!encoded) {
                                        throw IllegalStateException(
                                            "PNG encoding failed."
                                        )
                                    }

                                    postSuccess(
                                        result,
                                        stream.toByteArray()
                                    )
                                }
                            } finally {
                                bitmap.recycle()
                            }
                        }
                } catch (error: OutOfMemoryError) {
                    postError(
                        result,
                        "OUT_OF_MEMORY",
                        "PDF page is too large."
                    )
                } catch (error: Throwable) {
                    postError(
                        result,
                        "RENDER_FAILED",
                        error.message
                            ?: "Cannot render page."
                    )
                }
            }
        }
    }

    private fun closeDocument(
        call: MethodCall,
        result: MethodChannel.Result
    ) {
        val documentId =
            call.argument<String>("documentId")

        if (documentId.isNullOrBlank()) {
            result.success(null)
            return
        }

        executor.execute {
            val document =
                documents.remove(documentId)

            closeHandle(document)

            postSuccess(result, null)
        }
    }

    private fun validatePage(
        renderer: PdfRenderer,
        pageIndex: Int
    ) {
        if (pageIndex < 0 ||
            pageIndex >= renderer.pageCount
        ) {
            throw IndexOutOfBoundsException(
                "Invalid page index: $pageIndex"
            )
        }
    }

    private fun closeHandle(
        document: DocumentHandle?
    ) {
        if (document == null) return

        synchronized(document) {
            try {
                document.renderer.close()
            } catch (_: Throwable) {
            }

            try {
                document.descriptor.close()
            } catch (_: Throwable) {
            }
        }
    }

    private fun postSuccess(
        result: MethodChannel.Result,
        value: Any?
    ) {
        mainHandler.post {
            result.success(value)
        }
    }

    private fun postError(
        result: MethodChannel.Result,
        code: String,
        message: String
    ) {
        mainHandler.post {
            result.error(
                code,
                message,
                null
            )
        }
    }

    fun dispose() {
        if (disposed) return

        disposed = true

        val handles =
            documents.values.toList()

        documents.clear()

        handles.forEach { document ->
            closeHandle(document)
        }

        executor.shutdownNow()
    }
}