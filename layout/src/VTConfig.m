// VTConfig.m
#import "VTConfig.h"

@interface VTConfig ()
@property (nonatomic, strong) NSMutableDictionary *values;
@property (nonatomic, copy) NSString *path;
@end

@implementation VTConfig

+ (VTConfig *)shared {
    static VTConfig *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ c = [VTConfig new]; });
    return c;
}

- (instancetype)init {
    if (!(self = [super init])) return nil;
    _values = [NSMutableDictionary new];
    _path = @"/var/mobile/Library/Preferences/com.vantap.reborn.plist";
    return self;
}

- (void)load {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:self.path];
    if (d) [self.values addEntriesFromDictionary:d];
}

- (void)save {
    [self.values writeToFile:self.path atomically:YES];
}

- (BOOL)boolForKey:(NSString *)key   { return [self.values[key] boolValue]; }
- (float)floatForKey:(NSString *)key { return [self.values[key] floatValue]; }
- (void)setBool:(BOOL)v forKey:(NSString *)key  { self.values[key] = @(v); }
- (void)setFloat:(float)v forKey:(NSString *)key { self.values[key] = @(v); }
@end
