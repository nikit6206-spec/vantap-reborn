#pragma once
#include <array>
#include <cerrno>
#include <cstdint>
#include <cstring>
#include <string>
namespace pulsar_module {
constexpr unsigned MaxRegions=8192, MaxHeaderCandidates=32;
constexpr uint64_t UserLimit=0x0000800000000000ULL;
constexpr uint32_t MachMagic64=0xFEEDFACF, ExecuteProtection=4;
struct Region { uint64_t address=0,size=0,offset=0; std::string path; uint64_t fileID=0,device=0; uint32_t protection=0; };
struct Result {
    uint64_t base=0; int code=ENOENT; unsigned regions=0,hits=0,candidates=0;
    int headerCode=-1,fileCode=-1; bool fileVerified=false,executableProof=false;
    uint32_t protection=0;
};
template<class Query,class Read,class Verify> Result find(const std::string &name,Query query,Read read,Verify verify) {
    Result out;
    if (name.empty() || name.find('/')!=std::string::npos) {out.code=EINVAL;return out;}
    struct Candidate { Region region; Result result; };
    std::array<Candidate,MaxHeaderCandidates> candidates{};
    unsigned count=0;
    int lastError=ENOENT;
    auto choose=[&](const Candidate &candidate,unsigned total) {
        Result selected=candidate.result;
        selected.regions=out.regions;selected.hits=out.hits;selected.candidates=total;
        selected.protection=candidate.region.protection;selected.executableProof=true;selected.code=0;
        return selected;
    };
    uint64_t cursor=0;
    for (unsigned i=0;i<MaxRegions;++i) {
        Region r;
        const int error=query(cursor,r);
        if (error) {
            out.candidates=count;
            out.code=error==ENOENT && out.hits ? (count ? ENOEXEC : lastError) : error;
            return out;
        }
        ++out.regions;
        if (!r.size || r.address>=UserLimit || r.size>UserLimit-r.address || r.address+r.size<=cursor) {out.code=EINVAL;return out;}
        const auto slash=r.path.find_last_of('/');
        const auto base=r.path.substr(slash==std::string::npos ? 0 : slash+1);
        if (base==name) {
            if (!r.offset && r.size>=sizeof(uint32_t)) {
                ++out.hits;
                uint32_t magic=0;
                out.headerCode=read(r.address,&magic,sizeof(magic));
                out.fileCode=-1;
                const bool memoryValid=!out.headerCode && magic==MachMagic64;
                if (!memoryValid) out.fileCode=verify(r);
                if (memoryValid || !out.fileCode) {
                    Candidate candidate{r,out};
                    candidate.result.base=r.address;candidate.result.fileVerified=!memoryValid;
                    if (r.protection&ExecuteProtection) return choose(candidate,count+1);
                    if (count==MaxHeaderCandidates) {out.code=EOVERFLOW;out.candidates=count;return out;}
                    candidates[count++]=candidate;
                } else lastError=out.headerCode ? out.headerCode : ENOEXEC;
            }
            // Some images use a read-only header followed by executable text.
            // The executable region must belong to the same vnode and slide.
            if ((r.protection&ExecuteProtection) && r.address>=r.offset && r.fileID) {
                const uint64_t expected=r.address-r.offset;
                for (unsigned c=0;c<count;++c) {
                    const auto &candidate=candidates[c];
                    if (candidate.region.address==expected && candidate.region.fileID==r.fileID && candidate.region.device==r.device)
                        return choose(candidate,count);
                }
            }
        }
        cursor=r.address+r.size;
    }
    out.code=EOVERFLOW;out.candidates=count;
    return out;
}
template<class Query,class Read> Result find(const std::string &name,Query query,Read read) {
    return find(name,query,read,[](const Region &){return ENOTSUP;});
}
}
