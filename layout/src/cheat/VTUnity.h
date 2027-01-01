// VTUnity.h — kernel-read attach + Unity module base (Pulsar backend)
#pragma once
#include <cstdint>

namespace vt {
bool     attach();                 // find Standoff2, install libkrw reader, get task
bool     ready();
uint64_t read64(uint64_t addr);    // via Pulsar KernelProcessBackend
uint64_t klassAt(uint64_t rva);    // unity_base + RVA -> Il2CppClass*
uint64_t unityBase();
const char *statusLine();          // human readable for the watermark
}
