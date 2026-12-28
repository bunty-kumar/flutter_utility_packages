package com.bunty.native_pdf_viewer

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

class NativePdfViewerPlugin : FlutterPlugin {

    private var channel: MethodChannel? = null
    private var renderer: NativePdfRenderer? = null

    override fun onAttachedToEngine(
        flutterPluginBinding: FlutterPlugin.FlutterPluginBinding
    ) {
        val nativeRenderer = NativePdfRenderer()

        renderer = nativeRenderer

        channel = MethodChannel(
            flutterPluginBinding.binaryMessenger,
            CHANNEL_NAME
        ).also { methodChannel ->
            methodChannel.setMethodCallHandler(nativeRenderer)
        }
    }

    override fun onDetachedFromEngine(
        binding: FlutterPlugin.FlutterPluginBinding
    ) {
        channel?.setMethodCallHandler(null)
        channel = null

        renderer?.dispose()
        renderer = null
    }

    private companion object {
        const val CHANNEL_NAME =
            "com.bunty.native_pdf_viewer/channel"
    }
}