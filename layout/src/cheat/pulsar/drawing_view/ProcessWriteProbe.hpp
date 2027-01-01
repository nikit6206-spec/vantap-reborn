#pragma once
#include "ProcessReadProbe.hpp"
namespace pulsar_process {
using WriteProcess = int (*)(uint64_t,const void *,const void *,size_t);
struct WriteResult {
    int findCode=NotAttempted,writeCode=NotAttempted,readCode=NotAttempted,restoreCode=NotAttempted,restoreReadCode=NotAttempted;
    bool changed=false,restored=false;
    bool ready() const {return findCode==0 && writeCode==0 && readCode==0 && restoreCode==0 && restoreReadCode==0 && changed && restored;}
};
inline WriteResult probeWriteSelf(pid_t pid,FindProcess find,ReadProcess read,WriteProcess write) {
    WriteResult out;
    if (!find || !read || !write) {out.findCode=ENOSYS;return out;}
    if (pid<=0) {out.findCode=EINVAL;return out;}
    const auto process=find(pid);
    if (!process) {out.findCode=ESRCH;return out;}
    out.findCode=0;
    std::array<uint8_t,ProbeBytes> original{},replacement{},target{},copied{};
    for (size_t i=0;i<ProbeBytes;++i) {original[i]=uint8_t(ProbePatternStart+i*ProbePatternStep);replacement[i]=uint8_t(original[i]^0xffu);}
    target=original;
    out.writeCode=write(process,target.data(),replacement.data(),target.size());
    if (!out.writeCode) {
        out.readCode=read(process,target.data(),copied.data(),copied.size());
        out.changed=!out.readCode && copied==replacement;
    }
    // Always request restoration, even if the first write failed part-way.
    out.restoreCode=write(process,target.data(),original.data(),original.size());
    if (!out.restoreCode) {
        copied.fill(0);
        out.restoreReadCode=read(process,target.data(),copied.data(),copied.size());
        out.restored=!out.restoreReadCode && copied==original;
    }
    target=original;
    return out;
}
}
