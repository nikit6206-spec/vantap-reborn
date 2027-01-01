// game.mm — IL2CPP bindings (stubs until the Standoff 2 classes are mapped)
#include "game.h"
#include <dlfcn.h>

namespace il2c {

bool bind(void *handle) {
    if (!handle) return false;
    class_from_name = (t_class_from_name)dlsym(handle, "il2cpp_class_from_name");
    domain_get      = (t_domain_get)dlsym(handle, "il2cpp_domain_get");
    runtime_invoke  = (t_runtime_invoke)dlsym(handle, "il2cpp_runtime_invoke");
    resolve_icall   = (t_resolve_icall)dlsym(handle, "il2cpp_resolve_icall");
    return class_from_name && domain_get;
}

void *unity_camera_main() { return nullptr; }

bool world_to_screen(const Vec3 &world, Vec3 &screen) {
    (void)world; (void)screen;
    return false;
}

Vec3 transform_position(void *) { return Vec3{0, 0, 0}; }

void get_objects_of_type(void *, void **, int) { }

} // namespace il2c
