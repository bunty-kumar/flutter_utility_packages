#ifndef FLUTTER_PLUGIN_NATIVE_LOCATION_MANAGER_PLUGIN_H_
#define FLUTTER_PLUGIN_NATIVE_LOCATION_MANAGER_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <memory>

namespace native_location_manager {

class NativeLocationManagerPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows *registrar);

  NativeLocationManagerPlugin();

  virtual ~NativeLocationManagerPlugin();

  // Disallow copy and assign.
  NativeLocationManagerPlugin(const NativeLocationManagerPlugin&) = delete;
  NativeLocationManagerPlugin& operator=(const NativeLocationManagerPlugin&) = delete;

  // Called when a method is called on this plugin's channel from Dart.
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue> &method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
};

}  // namespace native_location_manager

#endif  // FLUTTER_PLUGIN_NATIVE_LOCATION_MANAGER_PLUGIN_H_
