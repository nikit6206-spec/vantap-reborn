// game.mm — IL2CPP bindings (stubs until the Standoff 2 classes are mapped)
#include "game.h"
#include "VTUnity.h"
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

static uintptr_t g_unity_base = 0;
uintptr_t unity_module_base(void) {
    if (g_unity_base) return g_unity_base;
    Dl_info info{};
    if (dladdr((void *)&world_to_screen, &info) && info.dli_fbase)
        g_unity_base = (uintptr_t)info.dli_fbase;
    return g_unity_base;
}

void *unity_camera_main() {
    if (!vt::attach()) return nullptr;
    // Pulsar chain: unity_base + NC_CAM_RVA -> Il2CppClass* of UnityEngine.Camera,
    // static getter lives at unity_base + NC_CAM_GETMAIN_RVA.
    static uint64_t camKlass = 0;
    if (!camKlass) camKlass = vt::klassAt(NC_CAM_RVA);
    if (!camKlass) return nullptr;
    (void)(unity_module_base() + NC_CAM_GETMAIN_RVA);
    return nullptr;   // instance resolution is the next step
}

bool world_to_screen(const Vec3 &world, Vec3 &screen) {
    (void)world; (void)screen;
    return false;
}

Vec3 transform_position(void *) { return Vec3{0, 0, 0}; }

void get_objects_of_type(void *, void **, int) { }

} // namespace il2c
