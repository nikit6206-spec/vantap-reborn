
// ================================================================================
// Все обновления тут:

#import <CoreFoundation/CoreFoundation.h>
#import <Foundation/Foundation.h>
#import <mach-o/loader.h>
#import <mach-o/fat.h>
#import <mach-o/dyld.h>
#import <mach-o/fat.h>
#import <mach-o/loader.h>
#import <mach-o/dyld.h>
#include <mach-o/dyld_images.h>
#import <mach/mach.h>
#import <mach/vm_page_size.h>
#import <mach/mach.h>
#import <mach/task_info.h>
#import <mach/mach_traps.h>
#import <stdio.h>
#import <stdlib.h>
#import <libgen.h>
#import <map>
#import <deque>
#import <vector>
#import <array>
#import <string>
#import <UIKit/UIKit.h>
#include <mach/mach.h>
#include <mach-o/dyld_images.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <limits.h>
#import "pid.h"


struct dyld_uuid_info64 {
    mach_vm_address_t    imageLoadAddress;
    uuid_t               imageUUID;
};

struct dyld_image_info64 {
    mach_vm_address_t    imageLoadAddress;
    mach_vm_address_t    imageFilePath;
    mach_vm_size_t       imageFileModDate;
};

struct dyld_all_image_infos64 {
    uint32_t version;
    uint32_t infoArrayCount;
    mach_vm_address_t infoArray;
    dyld_image_notifier  notification;
    bool                 processDetachedFromSharedRegion;
    bool libSystemInitialized;
    mach_vm_address_t            dyldImageLoadAddress;
    mach_vm_address_t            jitInfo;
    mach_vm_address_t            dyldVersion;
    mach_vm_address_t            errorMessage;
    uint64_t                    terminationFlags;
    mach_vm_address_t            coreSymbolicationShmPage;
    uint64_t                    systemOrderFlag;
    uint64_t                    uuidArrayCount;
    mach_vm_address_t            uuidArray;
    mach_vm_address_t            dyldAllImageInfosAddress;
    uint64_t                    initialImageCount;
    uint64_t                    errorKind;
    mach_vm_address_t            errorClientOfDylibPath;
    mach_vm_address_t            errorTargetDylibPath;
    mach_vm_address_t            errorSymbol;
    uint64_t                    sharedCacheSlide;
};



static PulsarAttachStatus g_attachStatus;
PulsarAttachStatus PulsarLastAttachStatus() { return g_attachStatus; }

pid_t get_pid_by_name(const char *keyword)
{
    const int available=proc_listallpids(nullptr,0);
    if (!keyword || !*keyword || available<=0 || available>65536) return -1;
    std::vector<pid_t> pids(static_cast<size_t>(available));
    const int received=proc_listallpids(pids.data(),static_cast<int>(pids.size()*sizeof(pid_t)));
    if (received<=0) return -1;
    const int count=received<available ? received : available;
    for (int i=0;i<count;++i) {
        char name[1000]{};
        if (proc_name(pids[i],name,sizeof(name))<=0) continue;
        if (strcasestr(name,keyword)) return pids[i];
    }
    return -1;
}
static task_t kernelReaderFallback(pid_t pid) {
    const task_t reader=PulsarOpenKernelReader(pid);
    if (reader) g_attachStatus.route=3;
    return reader;
}

task_t get_task_by_pid(pid_t pid)
{
    g_attachStatus = {};
    if (pid <= 0) { g_attachStatus.directCode = KERN_INVALID_ARGUMENT; return MACH_PORT_NULL; }

    processor_set_name_t setName = MACH_PORT_NULL;
    processor_set_t control = MACH_PORT_NULL;
    const host_t host = mach_host_self();
    g_attachStatus.enumerationStage = 1;
    kern_return_t kr = processor_set_default(host, &setName);
    if (kr == KERN_SUCCESS) {
        g_attachStatus.enumerationStage = 2;
        kr = host_processor_set_priv(host, setName, &control);
    }
    mach_port_deallocate(mach_task_self(), host);
    if (MACH_PORT_VALID(setName)) mach_port_deallocate(mach_task_self(), setName);
    if (kr != KERN_SUCCESS) {
        if (MACH_PORT_VALID(control)) mach_port_deallocate(mach_task_self(), control);
        g_attachStatus.enumerationCode = kr;
        return kernelReaderFallback(pid);
    }
    task_array_t tasks = nullptr;
    mach_msg_type_number_t count = 0;
    g_attachStatus.enumerationStage = 3;
    kr = processor_set_tasks(control, &tasks, &count);
    if (MACH_PORT_VALID(control)) mach_port_deallocate(mach_task_self(), control);
    g_attachStatus.enumerationCode = kr;
    if (kr != KERN_SUCCESS) return kernelReaderFallback(pid);
    g_attachStatus.taskCount = count;
    g_attachStatus.enumerationStage = 4;
    task_t selected = MACH_PORT_NULL;
    for (mach_msg_type_number_t i = 0; i < count; ++i) {
        int owner = -1;
        if (!MACH_PORT_VALID(selected) && pid_for_task(tasks[i], &owner) == KERN_SUCCESS && owner == pid) selected = tasks[i];
        else if (MACH_PORT_VALID(tasks[i])) mach_port_deallocate(mach_task_self(), tasks[i]);
    }
    if (tasks) vm_deallocate(mach_task_self(), reinterpret_cast<vm_address_t>(tasks), count * sizeof(task_t));
    if (MACH_PORT_VALID(selected)) g_attachStatus.route = 2;
    return selected ? selected : kernelReaderFallback(pid);
}

mach_vm_address_t get_image_base_address(mach_port_t task, const char *image_name)
__attribute__((__annotate__("indibran_use_stack bcf_prob=100 bcf_junkasm bcf_junkasm_minnum=3 bcf_junkasm_maxnum=6 constenc constenc_times=2 constenc_subxor constenc_subxor_prob=60 constenc_togv constenc_togv_prob=80 split_num=3 sub_prob=100 strcry_prob=100 adb antihook")))
{
    if (PulsarIsKernelReader(task)) return PulsarKernelModuleBase(image_name);
    task_dyld_info_data_t dyld_info;
    mach_msg_type_number_t count = TASK_DYLD_INFO_COUNT;
    kern_return_t kr = task_info(task, TASK_DYLD_INFO, (task_info_t)&dyld_info, &count);
    if (kr != KERN_SUCCESS)
    {
        fprintf(stderr, "task_info failed: %s\n", mach_error_string(kr));
        return 0;
    }

    struct dyld_all_image_infos64 infos;
    vm_size_t size = sizeof(infos);
    mach_msg_type_number_t read_size = 0;
    vm_offset_t read_mem = 0;

    kr = vm_read(task, (vm_address_t)dyld_info.all_image_info_addr, size, &read_mem, &read_size);
    if (kr != KERN_SUCCESS || read_size < sizeof(infos))
    {
        fprintf(stderr, "vm_read for dyld_all_image_infos64 failed: %s\n", mach_error_string(kr));
        return 0;
    }
    memcpy(&infos, (void *)read_mem, sizeof(infos));
    vm_deallocate(mach_task_self(), read_mem, read_size);

    uint32_t image_count = infos.infoArrayCount;
    mach_vm_address_t info_array_addr = infos.infoArray;
    vm_size_t image_info_size = image_count * sizeof(struct dyld_image_info64);
    struct dyld_image_info64 *image_infos = (struct dyld_image_info64 *)malloc(image_info_size);
    if (!image_infos) return 0;

    read_mem = 0;
    read_size = 0;
    kr = vm_read(task, (vm_address_t)info_array_addr, image_info_size, &read_mem, &read_size);
    if (kr != KERN_SUCCESS || read_size < image_info_size)
    {
        fprintf(stderr, "vm_read for image infos failed: %s\n", mach_error_string(kr));
        free(image_infos);
        return 0;
    }
    memcpy(image_infos, (void *)read_mem, image_info_size);
    vm_deallocate(mach_task_self(), read_mem, read_size);

    for (uint32_t i = 0; i < image_count; ++i)
    {
        char path_buffer[PATH_MAX] = {0};
        read_mem = 0;
        read_size = 0;
        kr = vm_read(task, (vm_address_t)image_infos[i].imageFilePath, PATH_MAX, &read_mem, &read_size);
        if (kr == KERN_SUCCESS)
        {
            size_t to_copy = read_size > PATH_MAX ? PATH_MAX : read_size;
            memcpy(path_buffer, (void *)read_mem, to_copy);
            vm_deallocate(mach_task_self(), read_mem, read_size);
        }

        if (kr == KERN_SUCCESS && strstr(path_buffer, image_name))
        {
            mach_vm_address_t base = image_infos[i].imageLoadAddress;
            free(image_infos);
            return base;
        }
    }

    free(image_infos);
    return 0;
}

