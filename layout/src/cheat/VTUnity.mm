// VTUnity.mm — attach to Standoff2 through the Pulsar kernel-read backend
#include "VTUnity.h"
#include "pulsar/helpers/pid.h"
#include "pulsar/helpers/KernelProcessBackend.h"
#include "pulsar/drawing_view/LibraryProbe.h"
#include "pulsar/unity_api/unity.h"

namespace vt {
static task_t   g_task  = MACH_PORT_NULL;
static uintptr_t g_base = 0;
static bool     g_ready = false;
static pid_t    g_pid   = 0;
static char     g_line[160] = "attach: idle";

bool attach() {
    if (g_ready) return true;
    g_pid = get_pid_by_name("Standoff2");
    if (g_pid <= 0) { snprintf(g_line, sizeof g_line, "attach: Standoff2 not found"); return false; }
    (void)PulsarLibraryProbeSummary();                 // dlsym libkrw plugin -> InstallKernelReader
    g_task = get_task_by_pid(g_pid);
    if (!g_task) { snprintf(g_line, sizeof g_line, "attach: pid %d, no task", g_pid); return false; }
    g_base = (uintptr_t)get_image_base_address(g_task, "UnityFramework");
    if (!g_base) { snprintf(g_line, sizeof g_line, "attach: no UnityFramework base"); return false; }
    g_ready = true;
    snprintf(g_line, sizeof g_line, "ok pid=%d base=0x%lx", g_pid, (unsigned long)g_base);
    return true;
}

bool ready() { return g_ready; }
uint64_t unityBase() { return g_base; }
uint64_t read64(uint64_t addr) { return Read<uint64_t>(addr, g_task); }

uint64_t klassAt(uint64_t rva) {
    if (!g_ready) return 0;
    const uint64_t k = Read<uint64_t>(g_base + rva, g_task);
    return k >= 0x100000000ULL ? k : 0;   // a live Il2CppClass* is above 4 GB
}

const char *statusLine() { return g_line; }
}
