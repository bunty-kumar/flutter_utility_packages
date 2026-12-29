//
//  Generated file. Do not edit.
//

// clang-format off

#include "generated_plugin_registrant.h"

#include <native_location_manager/native_location_manager_plugin.h>

void fl_register_plugins(FlPluginRegistry* registry) {
  g_autoptr(FlPluginRegistrar) native_location_manager_registrar =
      fl_plugin_registry_get_registrar_for_plugin(registry, "NativeLocationManagerPlugin");
  native_location_manager_plugin_register_with_registrar(native_location_manager_registrar);
}
