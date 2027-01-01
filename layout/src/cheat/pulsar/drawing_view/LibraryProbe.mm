#include "../helpers/KernelProcessBackend.h"
#import "LibraryProbe.h"
#include "KRWReadProbe.hpp"
#include "ProcessReadProbe.hpp"
#include "ProcessWriteProbe.hpp"
#include <atomic>
#include <mach-o/dyld.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>
#include <dlfcn.h>
#include <dirent.h>

namespace {
constexpr NSUInteger MaxRoots = 24, MaxDirectoryEntries = 512;
NSString *const HiddenRootParent = @"/private/var/containers/Bundle/Application";
NSString *const HiddenRootPrefix = @".jbroot-";
NSArray<NSString *> *coreLibraries() { return @[@"usr/lib/libkrw.0.dylib", @"usr/lib/libkrw.dylib"]; }
NSString *const PluginLibrary = @"usr/lib/libkrw/libkrw-relaxin.dylib";
NSArray<NSString *> *jailbreakLibraries() { return @[@"basebin/libjailbreak.dylib", @"usr/lib/libjailbreak.dylib"]; }
void addRoot(NSMutableArray<NSString *> *roots, NSString *path) {
    if (!path.length || roots.count >= MaxRoots) return;
    NSString *resolved = path.stringByResolvingSymlinksInPath.stringByStandardizingPath;
    if (resolved.isAbsolutePath && ![roots containsObject:resolved]) [roots addObject:resolved];
}
NSString *probe(NSArray<NSString *> *roots, NSArray<NSString *> *relativePaths, NSString **foundPath = nullptr) {
    int failure = ENOENT;
    for (NSUInteger i = 0; i < roots.count; ++i) {
        for (NSString *relative in relativePaths) {
            NSString *path = [roots[i] stringByAppendingPathComponent:relative];
            struct stat info{};
            if (stat(path.fileSystemRepresentation, &info) != 0) {
                const int code = errno;
                if (code != ENOENT && code != ENOTDIR) failure = code;
                continue;
            }
            if (!S_ISREG(info.st_mode)) continue;
            if (access(path.fileSystemRepresentation, R_OK) == 0) {
                if (foundPath) *foundPath = path;
                return [NSString stringWithFormat:@"readable@%lu", (unsigned long)i];
            }
            failure = errno;
        }
    }
    return [NSString stringWithFormat:@"not-seen(e=%d)", failure];
}
static NSString *loadedJailbreakRoot;
static std::atomic<bool> runtimeStarted{false}, runtimeDone{false};
static pulsar_krw::Result runtimeResult;
static pulsar_process::Result processResult;
static pulsar_process::WriteResult writeResult;
void startRuntimeProbe(void *plugin, void *jailbreakLibrary) {
    if (!plugin) return;
    dlerror();
    auto initialize = reinterpret_cast<krw_plugin_initializer_t>(dlsym(plugin, "krw_initializer"));
    if (!initialize || dlerror()) return;
    runtimeStarted.store(true);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        runtimeResult = pulsar_krw::probe(initialize);
        if (runtimeResult.headerValid && jailbreakLibrary) {
            dlerror();
            auto find = reinterpret_cast<pulsar_process::FindProcess>(dlsym(jailbreakLibrary, "proc_find"));
            const bool foundFind = find && !dlerror();
            dlerror();
            auto read = reinterpret_cast<pulsar_process::ReadProcess>(dlsym(jailbreakLibrary, "proc_vreadbuf"));
            const bool foundRead = read && !dlerror();
            processResult = pulsar_process::probeSelf(getpid(), foundFind ? find : nullptr, foundRead ? read : nullptr);
            if (processResult.matches) {
                PulsarInstallKernelReader(find, read);
                if (PulsarKernelWritesConfigured()) {
                    dlerror();
                    auto write=reinterpret_cast<pulsar_process::WriteProcess>(dlsym(jailbreakLibrary,"proc_vwritebuf"));
                    if (dlerror()) write=nullptr;
                    writeResult=pulsar_process::probeWriteSelf(getpid(),find,read,write);
                    if (writeResult.ready()) PulsarInstallKernelWriter(write);
                }
            }
        }
        runtimeDone.store(true, std::memory_order_release);
    });
}
NSString *runtimeReport() {
    if (!runtimeStarted.load()) return @"Relaxin runtime: not started (no initializer)";
    if (!runtimeDone.load(std::memory_order_acquire)) return @"Relaxin runtime: initialization pending";
    const auto &r = runtimeResult;
    NSString *header = !r.headerChecked ? @"not read" : (r.headerValid ? @"OK" : @"unexpected");
    return [NSString stringWithFormat:@"Relaxin runtime: init=%d v=%llu read=%d base=%d probe=%d header=%@\nSelf process: find=%d read=%d match=%@\nSelf write: find=%d write=%d read=%d match=%d restore=%d verify=%d restored=%d",
        r.initCode, (unsigned long long)r.version, (int)r.hasRead, r.baseCode, r.readCode, header, processResult.findCode, processResult.readCode, processResult.matches ? @"OK" : @"not confirmed", writeResult.findCode,writeResult.writeCode,writeResult.readCode,writeResult.changed,writeResult.restoreCode,writeResult.restoreReadCode,writeResult.restored];
}
NSString *loadReport(NSString *path, NSArray<NSString *> *symbols, void **handle) {
    if (!path.length) return @"not attempted (file not seen)";
    dlerror();
    *handle = dlopen(path.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL);
    if (!*handle) {
        const char *raw = dlerror();
        NSString *message = raw ? [NSString stringWithUTF8String:raw] : @"unknown loader error";
        if (!message) message = @"invalid loader message";
        message = [[message stringByReplacingOccurrencesOfString:path withString:path.lastPathComponent]
                    stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
        if (message.length > 240) message = [[message substringToIndex:240] stringByAppendingString:@"..."];
        return [@"FAILED: " stringByAppendingString:message];
    }
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
    for (NSString *symbol in symbols) {
        dlerror();
        void *address = dlsym(*handle, symbol.UTF8String);
        const char *failure = dlerror();
        if (!address || failure) [missing addObject:symbol];
    }
    if (missing.count) return [@"loaded; missing " stringByAppendingString:[missing componentsJoinedByString:@","]];
    return @"loaded; exports found";
}

}

NSString *PulsarLibraryProbeSummary(void) {
    static NSString *summary;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray<NSString *> *roots = [NSMutableArray array];
        addRoot(roots, @"/"); addRoot(roots, @"/var/jb");
        addRoot(roots, [NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@".jbroot"]);
        NSDictionary<NSString *, NSString *> *environment = NSProcessInfo.processInfo.environment;
        for (NSString *key in @[@"JBROOT", @"JB_ROOT_PATH", @"DYLD_ROOT_PATH"]) addRoot(roots, environment[key]);
        const uint32_t count = MIN(_dyld_image_count(), 4096u);
        for (uint32_t i = 0; i < count; ++i) {
            const char *name = _dyld_get_image_name(i);
            if (!name) continue;
            NSString *path = [NSString stringWithUTF8String:name];
            for (NSString *suffix in @[@"/basebin/libjailbreak.dylib", @"/usr/lib/libjailbreak.dylib"])
                if ([path hasSuffix:suffix]) addRoot(roots, [path substringToIndex:path.length - suffix.length]);
        }
        // Only direct child directory names are inspected, without recursive traversal.
        int scanError = 0;
        NSUInteger entries = 0;
        DIR *directory = opendir(HiddenRootParent.fileSystemRepresentation);
        if (!directory) scanError = errno;
        else {
            while (true) {
                errno = 0;
                const struct dirent *entry = readdir(directory);
                if (!entry) { scanError = errno; break; }
                if (++entries > MaxDirectoryEntries || roots.count >= MaxRoots) { scanError = EOVERFLOW; break; }
                NSString *name = [NSString stringWithUTF8String:entry->d_name];
                if ([name hasPrefix:HiddenRootPrefix]) addRoot(roots, [HiddenRootParent stringByAppendingPathComponent:name]);
            }
            closedir(directory);
        }
        NSString *corePath = nil, *pluginPath = nil, *jbPath = nil;
        NSString *coreState = probe(roots, coreLibraries(), &corePath);
        NSString *pluginState = probe(roots, @[PluginLibrary], &pluginPath);
        NSString *jbState = probe(roots, jailbreakLibraries(), &jbPath);
        // Handles remain valid for the HUD lifetime, including the one-time runtime probe.
        static void *coreHandle = nullptr, *pluginHandle = nullptr, *jbHandle = nullptr;
        NSString *coreLoad = loadReport(corePath, @[@"kbase", @"kread"], &coreHandle);
        NSString *pluginLoad = loadReport(pluginPath, @[@"krw_initializer"], &pluginHandle);
        NSString *jbLoad = loadReport(jbPath, @[@"proc_find", @"proc_vreadbuf"], &jbHandle);
        summary = [NSString stringWithFormat:@"KRW files: core=%@ plugin=%@\nJB library=%@ roots=%lu scan=%d\nKRW loader: %@\nPlugin loader: %@\nJB loader: %@",
            coreState, pluginState, jbState, (unsigned long)roots.count, scanError, coreLoad, pluginLoad, jbLoad];
        if(jbHandle&&pluginHandle&&jbPath.length&&pluginPath.length){
            for(NSString *suffix in @[@"/basebin/libjailbreak.dylib",@"/usr/lib/libjailbreak.dylib"]){
                if([jbPath hasSuffix:suffix]){
                    NSString *candidate=[jbPath substringToIndex:jbPath.length-suffix.length];
                    if([pluginPath hasPrefix:[candidate stringByAppendingString:@"/"]])loadedJailbreakRoot=[candidate copy];
                }
            }
        }
        startRuntimeProbe(pluginHandle, jbHandle);
    });
    return [summary stringByAppendingFormat:@"\n%@", runtimeReport()];
}

NSString *PulsarLoadedJailbreakRoot(void){
    (void)PulsarLibraryProbeSummary();
    if(!runtimeDone.load(std::memory_order_acquire)||!processResult.matches)return nil;
    return loadedJailbreakRoot;
}
