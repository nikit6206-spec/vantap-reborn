#pragma once
#include <cerrno>
#include <cstdint>
#include <fcntl.h>
#include <limits.h>
#include <string>
#include <sys/stat.h>
#include <unistd.h>
#include "ModuleRegionReader.hpp"

namespace pulsar_module_file {
constexpr uint32_t Magic64=0xFEEDFACF, CpuArm64=0x0100000C, KindDylib=6, MaxCommands=32768;
struct Header { uint32_t magic,cpu,subtype,kind,commands,commandBytes,flags,reserved; };
static_assert(sizeof(Header)==32,"Mach-O 64 header layout");
inline int validate(const Header &h,uint64_t fileBytes) {
    if (fileBytes<sizeof(Header) || h.magic!=Magic64 || h.cpu!=CpuArm64 || h.kind!=KindDylib) return ENOEXEC;
    if (!h.commands || h.commands>MaxCommands || h.commandBytes<uint64_t(h.commands)*8 || h.commandBytes>fileBytes-sizeof(Header)) return ENOEXEC;
    return 0;
}
inline int verify(const pulsar_module::Region &region) {
    const auto &path=region.path;
    if (!region.fileID) return ENOTSUP;
    if (path.empty() || path.front()!='/' || path.size()>=PATH_MAX) return EINVAL;
    const int fd=open(path.c_str(),O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd<0) return errno;
    struct stat s{};
    Header h{};
    int code=0;
    if (fstat(fd,&s)!=0) code=errno;
    else if (!S_ISREG(s.st_mode) || s.st_size<static_cast<off_t>(sizeof(h))) code=ENOEXEC;
    else if (static_cast<uint64_t>(s.st_ino)!=region.fileID || static_cast<uint32_t>(s.st_dev)!=region.device) code=ESTALE;
    else {
        ssize_t got;
        do { got=pread(fd,&h,sizeof(h),0); } while (got<0 && errno==EINTR);
        if (got!=static_cast<ssize_t>(sizeof(h))) code=got<0 ? errno : EIO;
        else code=validate(h,static_cast<uint64_t>(s.st_size));
    }
    close(fd);
    return code;
}
}
