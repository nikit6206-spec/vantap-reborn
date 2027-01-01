#pragma once
#import <Foundation/Foundation.h>
#include <mach/mach.h>
#include <cstdint>
#include <sys/types.h>
using PulsarFindProcess = uint64_t (*)(pid_t);
using PulsarReadProcess = int (*)(uint64_t, const void *, void *, size_t);
using PulsarWriteProcess = int (*)(uint64_t,const void *,const void *,size_t);
bool PulsarKernelWritesConfigured(void);
void PulsarInstallKernelWriter(PulsarWriteProcess write);
bool PulsarWriteKernelProcess(uintptr_t address,const void *value,size_t count);
// An internal reader token. It must never be passed to a Mach API.
constexpr task_t PulsarKernelReaderToken = static_cast<task_t>(UINT32_MAX - 1);
void PulsarInstallKernelReader(PulsarFindProcess find, PulsarReadProcess read);
task_t PulsarOpenKernelReader(pid_t pid);
bool PulsarIsKernelReader(task_t task);
bool PulsarKernelReaderAlive(void);
bool PulsarKernelReaderPID(pid_t &pid);
bool PulsarReadKernelProcess(uintptr_t address, void *out, size_t count);
mach_vm_address_t PulsarKernelModuleBase(const char *module);
// Walks the game's memory map: returns the next region at or after *cursor.
bool PulsarKernelRegionNext(uint64_t *cursor, uint64_t *address, uint64_t *size, uint32_t *protection);
NSString *PulsarKernelReaderStatus(void);
