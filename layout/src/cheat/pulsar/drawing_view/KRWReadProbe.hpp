#pragma once
#include "vendor/libkrw/libkrw_plugin.h"
#include <cerrno>
#include <cstdint>

namespace pulsar_krw {
constexpr uint32_t KernelMachMagic64 = 0xFEEDFACF;
constexpr size_t HeaderProbeBytes = sizeof(uint32_t);
constexpr int NotAttempted = -1;
constexpr uint64_t MinimumProbeAddress = 0x10000;
struct Result {
    int initCode = NotAttempted, baseCode = NotAttempted, readCode = NotAttempted;
    uint64_t version = 0;
    bool hasRead = false, hasBase = false, headerChecked = false, headerValid = false;
};
inline Result probe(krw_plugin_initializer_t initialize) {
    Result out;
    if (!initialize) { out.initCode = ENOSYS; return out; }
    krw_handlers_s handlers{};
    handlers.version = LIBKRW_HANDLERS_VERSION;
    out.initCode = initialize(&handlers);
    out.version = handlers.version;
    if (out.initCode != 0) return out;
    if (handlers.version != LIBKRW_HANDLERS_VERSION) { out.baseCode = ENOTSUP; return out; }
    out.hasRead = handlers.kread != nullptr;
    out.hasBase = handlers.kbase != nullptr;
    if (!out.hasBase || !out.hasRead) { out.baseCode = ENOTSUP; return out; }
    uint64_t address = 0;
    out.baseCode = handlers.kbase(&address);
    if (out.baseCode != 0) return out;
    if (address < MinimumProbeAddress || (address & (HeaderProbeBytes - 1)) != 0 || address > UINT64_MAX - HeaderProbeBytes) {
        out.baseCode = EINVAL;
        return out;
    }
    uint32_t magic = 0;
    out.readCode = handlers.kread(address, &magic, HeaderProbeBytes);
    if (out.readCode != 0) return out;
    out.headerChecked = true;
    out.headerValid = magic == KernelMachMagic64;
    return out;
}
}
