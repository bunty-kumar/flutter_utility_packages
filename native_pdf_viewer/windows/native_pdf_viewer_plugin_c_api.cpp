#include "include/native_pdf_viewer/native_pdf_viewer_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "native_pdf_viewer_plugin.h"

void NativePdfViewerPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  native_pdf_viewer::NativePdfViewerPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
