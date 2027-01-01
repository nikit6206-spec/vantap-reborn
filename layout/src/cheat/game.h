// game.h — IL2CPP glue for Standoff 2 (dump: 27 592 types, Camera @ TypeDef 8113)
#pragma once
#include <cstdint>
#include <string>

#include "pulsar_offsets.h"   // Pulsar external source, iOS 1.2.0 / build 120

struct MonoBehaviour { void *klass; void *monitor; };

namespace il2c {
typedef void        (*t_il2cpp_init)(const char *);
typedef void       *(*t_class_from_name)(void *image, const char *ns, const char *name);
typedef void       *(*t_domain_get)(void);
typedef void       *(*t_assembly_get_image)(void *asm_);
typedef void       *(*t_domain_assembly_open)(void *domain, const char *name);
typedef void       *(*t_object_new)(void *klass);
typedef void       *(*t_resolve_icall)(const char *name);
typedef void       *(*t_runtime_invoke)(void *method, void *obj, void **params, void **exc);
typedef void       *(*t_class_get_method_from_name)(void *klass, const char *name, int argc);
typedef void       *(*t_field_get_value_object)(void *field, void *obj);
typedef void       *(*t_class_get_field_from_name)(void *klass, const char *name);
typedef void      **(*t_class_get_fields)(void *klass, size_t *count);
typedef void       *(*t_class_get_parent)(void *klass);
typedef const char *(*t_class_get_name)(void *klass);

inline t_class_from_name           class_from_name;
inline t_domain_get                domain_get;
inline t_domain_assembly_open      domain_assembly_open;
inline t_assembly_get_image        assembly_get_image;
inline t_object_new                object_new;
inline t_resolve_icall             resolve_icall;
inline t_runtime_invoke            runtime_invoke;
inline t_class_get_method_from_name class_get_method_from_name;

// runtime addresses resolved from the loaded il2cpp module (see cheat/runtime.cpp)
bool bind(void *il2cpp_handle);
uintptr_t unity_module_base(void);

// UnityEngine bindings, pulled in by name from the dump (see offsets/s2_offsets.h)
void *unity_camera_main();           // Camera.get_main()   RVA 0x8223884
struct Vec3 { float x, y, z; };
bool  world_to_screen(const Vec3 &world, Vec3 &screen);   // Camera.WorldToScreenPoint(Vector3) RVA 0x822314C
Vec3  transform_position(void *transform);
void  get_objects_of_type(void *klass, void **out, int max);  // UnityEngine.Object.FindObjectsOfType

} // namespace il2c
