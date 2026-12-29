#ifndef FLUTTER_PLUGIN_NATIVE_LOCATION_MANAGER_PLUGIN_H_
#define FLUTTER_PLUGIN_NATIVE_LOCATION_MANAGER_PLUGIN_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

#ifdef FLUTTER_PLUGIN_IMPL
#define FLUTTER_PLUGIN_EXPORT __attribute__((visibility("default")))
#else
#define FLUTTER_PLUGIN_EXPORT
#endif

typedef struct _NativeLocationManagerPlugin NativeLocationManagerPlugin;
typedef struct {
  GObjectClass parent_class;
} NativeLocationManagerPluginClass;

FLUTTER_PLUGIN_EXPORT GType native_location_manager_plugin_get_type();

FLUTTER_PLUGIN_EXPORT void native_location_manager_plugin_register_with_registrar(
    FlPluginRegistrar* registrar);

G_END_DECLS

#endif  // FLUTTER_PLUGIN_NATIVE_LOCATION_MANAGER_PLUGIN_H_
