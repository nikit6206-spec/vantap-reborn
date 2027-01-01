#import "KernelProcessBackend.h"
#include "libproc.h"
#include "proc_info.h"
#include "ModuleRegionReader.hpp"
#include "ModuleFileHeader.hpp"
#include <chrono>
#include <mutex>
#include <cstring>

namespace {
constexpr size_t MaxReadBytes=4*1024*1024,MaxWriteBytes=64*1024;
constexpr uint64_t RefreshMilliseconds=16, ModuleRetryMilliseconds=2000;
struct Identity { uint64_t seconds=0,micros=0; };
struct State {
    PulsarFindProcess find=nullptr;
    PulsarReadProcess read=nullptr;
    PulsarWriteProcess write=nullptr;
    uint64_t writes=0,writeErrors=0; int lastWrite=0;
    pid_t pid=0;
    uint64_t process=0,refresh=0,moduleAttempt=0,moduleBase=0;
    Identity identity;
    int attachCode=EAGAIN,lastRead=0,moduleCode=-1;
    uint64_t reads=0,errors=0;
    unsigned regions=0,hits=0;
    int headerCode=-1,fileCode=-1;
    bool fileVerified=false,executableProof=false;
    unsigned candidates=0; uint32_t protection=0;
    bool modulePending=false;
    std::string module;
} state;
std::mutex guard;
uint64_t nowMs() { return static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count()); }
bool same(Identity a,Identity b) { return a.seconds==b.seconds && a.micros==b.micros; }
int identityFor(pid_t pid,Identity &out) {
    proc_bsdinfo info{};
    errno=0;
    const int received=proc_pidinfo(pid,PROC_PIDTBSDINFO,0,&info,sizeof(info));
    if (received!=static_cast<int>(sizeof(info))) return errno ? errno : EIO;
    if (info.pbi_pid!=static_cast<uint32_t>(pid)) return ESRCH;
    out={info.pbi_start_tvsec,info.pbi_start_tvusec};
    return 0;
}
bool detachLocked(int code) {
    state.attachCode=code; state.pid=0; state.process=0;
    state.moduleBase=0; state.modulePending=false; state.moduleCode=ECANCELED;
    state.moduleAttempt=0; state.module.clear();
    return false;
}
bool refreshLocked(bool force) {
    if (!state.pid || !state.find || !state.read) return false;
    const auto now=nowMs();
    if (!force && state.process && now-state.refresh<RefreshMilliseconds) return true;
    Identity current;
    const int error=identityFor(state.pid,current);
    if (error || !same(current,state.identity)) return detachLocked(error ? error : ESRCH);
    // The provider returns a borrowed pointer; re-resolve it on each refresh.
    state.process=state.find(state.pid);
    state.refresh=now;
    if (!state.process) return detachLocked(ESRCH);
    state.attachCode=0;
    return true;
}
int readLocked(uintptr_t at,void *out,size_t bytes) {
    if (!out || !bytes || bytes>MaxReadBytes) return EINVAL;
    if (at<0x10000 || at>=pulsar_module::UserLimit || bytes>pulsar_module::UserLimit-at) {
        std::memset(out,0,bytes); return EINVAL;
    }
    if (!refreshLocked(false)) { std::memset(out,0,bytes); return state.attachCode; }
    ++state.reads;
    const int code=state.read(state.process,reinterpret_cast<const void *>(at),out,bytes);
    state.lastRead=code;
    if (code) { ++state.errors; std::memset(out,0,bytes); }
    return code;
}
}

bool PulsarKernelWritesConfigured(void) {
#if PULSAR_ESP_ISOLATION
    return false;
#else
    static bool configured=false;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSString *path=[NSBundle.mainBundle pathForResource:@"Features" ofType:@"plist"];
        NSDictionary *values=path ? [NSDictionary dictionaryWithContentsOfFile:path] : nil;
        configured=[values[@"EnableNonESP"] isKindOfClass:NSNumber.class] && [values[@"EnableNonESP"] boolValue] &&
                   [values[@"AllowKernelWrites"] isKindOfClass:NSNumber.class] && [values[@"AllowKernelWrites"] boolValue];
    });
    return configured;
#endif
}
void PulsarInstallKernelWriter(PulsarWriteProcess write) {
    std::lock_guard<std::mutex> lock(guard);
    state.write=PulsarKernelWritesConfigured() ? write : nullptr;
}
bool PulsarWriteKernelProcess(uintptr_t address,const void *value,size_t count) {
    std::lock_guard<std::mutex> lock(guard);
    int code=0;
    if (!PulsarKernelWritesConfigured() || !state.write) code=EPERM;
    else if (!value || !count || count>MaxWriteBytes || address<0x10000 || address>=pulsar_module::UserLimit || count>pulsar_module::UserLimit-address) code=EINVAL;
    else if (!refreshLocked(true)) code=state.attachCode;
    if (!code) {
        proc_regionwithpathinfo info{};
        errno=0;
        const int received=proc_pidinfo(state.pid,PROC_PIDREGIONPATHINFO,address,&info,sizeof(info));
        if (received!=static_cast<int>(sizeof(info))) code=errno ? errno : EIO;
        else {
            const auto &region=info.prp_prinfo;
            if ((region.pri_flags&PROC_REGION_SUBMAP) || !(region.pri_protection&VM_PROT_WRITE) || (region.pri_protection&VM_PROT_EXECUTE)) code=EACCES;
            else if (region.pri_address>address || region.pri_size>pulsar_module::UserLimit-region.pri_address ||
                     count>region.pri_size || address-region.pri_address>region.pri_size-count) code=EFAULT;
        }
    }
    if (!code) {++state.writes;code=state.write(state.process,reinterpret_cast<const void *>(address),value,count);}
    state.lastWrite=code;
    if (code) ++state.writeErrors;
    return code==0;
}
void PulsarInstallKernelReader(PulsarFindProcess find,PulsarReadProcess read) {
    std::lock_guard<std::mutex> lock(guard);
    state.find=find; state.read=read;
}
bool PulsarIsKernelReader(task_t task) { return task==PulsarKernelReaderToken; }
task_t PulsarOpenKernelReader(pid_t pid) {
    std::lock_guard<std::mutex> lock(guard);
    if (!state.find || !state.read || pid<=0) { state.attachCode=EAGAIN; return MACH_PORT_NULL; }
    Identity identity;
    const int code=identityFor(pid,identity);
    if (code) { state.attachCode=code; return MACH_PORT_NULL; }
    if (state.pid!=pid || !same(identity,state.identity)) {
        state.pid=pid; state.identity=identity; state.process=0; state.refresh=0;
        state.moduleBase=0; state.moduleAttempt=0; state.modulePending=false; state.module.clear();
        state.reads=state.errors=state.writes=state.writeErrors=0; state.lastWrite=0; state.moduleCode=-1; state.regions=state.hits=0; state.headerCode=state.fileCode=-1; state.fileVerified=false; state.executableProof=false; state.candidates=0; state.protection=0;
    }
    return refreshLocked(true) ? PulsarKernelReaderToken : MACH_PORT_NULL;
}
bool PulsarKernelReaderAlive(void) {
    std::lock_guard<std::mutex> lock(guard);
    return refreshLocked(false);
}
bool PulsarKernelReaderPID(pid_t &pid) {
    std::lock_guard<std::mutex> lock(guard);
    if (!refreshLocked(false)) return false;
    pid = state.pid;
    return pid > 1;
}
bool PulsarReadKernelProcess(uintptr_t address,void *out,size_t count) {
    std::lock_guard<std::mutex> lock(guard);
    return readLocked(address,out,count)==0;
}
mach_vm_address_t PulsarKernelModuleBase(const char *module) {
    if (!module || !*module) return 0;
    pid_t pid=0;
    Identity identity;
    std::string name(module);
    {
        std::lock_guard<std::mutex> lock(guard);
        if (!refreshLocked(false)) return 0;
        if (state.module==name && state.moduleBase) return state.moduleBase;
        if (state.modulePending || (state.moduleAttempt && nowMs()-state.moduleAttempt<ModuleRetryMilliseconds)) return 0;
        pid=state.pid; identity=state.identity;
        state.module=name; state.moduleAttempt=nowMs(); state.modulePending=true; state.moduleCode=EINPROGRESS;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0), ^{
        auto query=[&](uint64_t at,pulsar_module::Region &out) {
            Identity live;
            const int life=identityFor(pid,live);
            if (life || !same(live,identity)) return life ? life : ESRCH;
            proc_regionwithpathinfo info{};
            errno=0;
            const int received=proc_pidinfo(pid,PROC_PIDREGIONPATHINFO,at,&info,sizeof(info));
            if (received!=static_cast<int>(sizeof(info))) return errno ? errno : ENOENT;
            out.address=info.prp_prinfo.pri_address; out.size=info.prp_prinfo.pri_size; out.offset=info.prp_prinfo.pri_offset;
            out.fileID=info.prp_vip.vip_vi.vi_stat.vst_ino; out.device=info.prp_vip.vip_vi.vi_stat.vst_dev;
            out.protection=info.prp_prinfo.pri_protection;
            const size_t length=strnlen(info.prp_vip.vip_path,sizeof(info.prp_vip.vip_path));
            if (length<sizeof(info.prp_vip.vip_path)) out.path.assign(info.prp_vip.vip_path,length);
            return 0;
        };
        auto read=[&](uint64_t at,void *out,size_t bytes) {
            std::lock_guard<std::mutex> lock(guard);
            if (state.pid!=pid || !same(state.identity,identity)) return ESRCH;
            return readLocked(at,out,bytes);
        };
        const auto found=pulsar_module::find(name,query,read,pulsar_module_file::verify);
        std::lock_guard<std::mutex> lock(guard);
        if (state.pid==pid && same(state.identity,identity) && state.module==name) {
            state.modulePending=false; state.moduleBase=found.base; state.moduleCode=found.code;
            state.regions=found.regions; state.hits=found.hits;
            state.headerCode=found.headerCode; state.fileCode=found.fileCode; state.fileVerified=found.fileVerified;
            state.executableProof=found.executableProof; state.protection=found.protection; state.candidates=found.candidates;
        }
    });
    return 0;
}
bool PulsarKernelRegionNext(uint64_t *cursor, uint64_t *address, uint64_t *size, uint32_t *protection) {
    std::lock_guard<std::mutex> lock(guard);
    if (!cursor || !address || !size || !protection) return false;
    if (!refreshLocked(false)) return false;
    proc_regionwithpathinfo info{};
    errno=0;
    const int received=proc_pidinfo(state.pid,PROC_PIDREGIONPATHINFO,*cursor,&info,sizeof(info));
    if (received!=static_cast<int>(sizeof(info))) return false;
    const auto &region=info.prp_prinfo;
    if (region.pri_address+region.pri_size<=*cursor) return false;
    *address=region.pri_address; *size=region.pri_size; *protection=region.pri_protection;
    *cursor=region.pri_address+region.pri_size;
    return true;
}
NSString *PulsarKernelReaderStatus(void) {
    std::lock_guard<std::mutex> lock(guard);
    return [NSString stringWithFormat:@"Kernel reader: ready=%d pid=%d attach=%d reads=%llu errors=%llu last=%d\nModule: pending=%d code=%d regions=%u hits=%u found=%d headerRead=%d fileCheck=%d via=%s prot=%u exec=%d candidates=%u\nKernel writer: configured=%d ready=%d writes=%llu errors=%llu last=%d",
        state.find && state.read,state.pid,state.attachCode,(unsigned long long)state.reads,(unsigned long long)state.errors,state.lastRead,
        state.modulePending,state.moduleCode,state.regions,state.hits,state.moduleBase!=0,state.headerCode,state.fileCode,state.moduleBase ? (state.fileVerified ? "file" : "memory") : "none",state.protection,state.executableProof,state.candidates,PulsarKernelWritesConfigured(),state.write!=nullptr,(unsigned long long)state.writes,(unsigned long long)state.writeErrors,state.lastWrite];
}
