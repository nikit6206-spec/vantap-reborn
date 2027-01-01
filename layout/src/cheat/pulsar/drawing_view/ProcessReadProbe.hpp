#pragma once
#include <array>
#include <cerrno>
#include <cstdint>
#include <cstring>
#include <sys/types.h>

namespace pulsar_process {
// Signatures from roothide/Dopamine 3.x libjailbreak kernel.h and primitives.h.
using FindProcess = uint64_t (*)(pid_t);
using ReadProcess = int (*)(uint64_t, const void *, void *, size_t);
constexpr size_t ProbeBytes = 32;
constexpr uint8_t ProbePatternStep = 7, ProbePatternStart = 0x31;
constexpr int NotAttempted = -1;
struct Result {
    int findCode = NotAttempted, readCode = NotAttempted;
    bool matches = false;
};
inline Result probeSelf(pid_t ownPid, FindProcess find, ReadProcess read) {
    Result out;
    if (!find || !read) { out.findCode = ENOSYS; return out; }
    if (ownPid <= 0) { out.findCode = EINVAL; return out; }
    const uint64_t process = find(ownPid);
    if (!process) { out.findCode = ESRCH; return out; }
    out.findCode = 0;
    std::array<uint8_t, ProbeBytes> expected{}, copied{};
    for (size_t i = 0; i < expected.size(); ++i)
        expected[i] = uint8_t(ProbePatternStart + i * ProbePatternStep);
    out.readCode = read(process, expected.data(), copied.data(), copied.size());
    if (out.readCode == 0) out.matches = std::memcmp(expected.data(), copied.data(), copied.size()) == 0;
    return out;
}
}
