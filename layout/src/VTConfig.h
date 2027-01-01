// VTConfig.h — persistence for menu state (JSON on disk)
#import <Foundation/Foundation.h>

@interface VTConfig : NSObject
@property (class, nonatomic, readonly) VTConfig *shared;
- (void)load;
- (void)save;
- (BOOL)boolForKey:(NSString *)key;
- (float)floatForKey:(NSString *)key;
- (void)setBool:(BOOL)v forKey:(NSString *)key;
- (void)setFloat:(float)v forKey:(NSString *)key;
@end
