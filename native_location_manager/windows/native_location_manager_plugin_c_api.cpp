#include "include/native_location_manager/native_location_manager_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "native_location_manager_plugin.h"

void NativeLocationManagerPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  native_location_manager::NativeLocationManagerPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
