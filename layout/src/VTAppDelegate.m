// VTAppDelegate.m
#import "VTAppDelegate.h"
#import "VTMenuPanel.h"
#import "VTRenderer.h"
#import "VTConfig.h"

@implementation VTHUDWindow
// mirror of the recovered HUDMainWindow: sits above everything, is not hit-testable by the game
+ (BOOL)_isSystemWindow { return YES; }
- (BOOL)_isWindowServerHostingManaged { return NO; }
- (BOOL)_ignoresHitTest { return NO; }
- (BOOL)_isSecure { return YES; }
- (BOOL)_shouldCreateContextAsSecure { return YES; }
@end

@implementation VTOverlayController
- (void)loadView {
    self.view = [[UIView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.view.backgroundColor = UIColor.clearColor;
    self.view.userInteractionEnabled = NO;

    VTRendererView *gl = [[VTRendererView alloc] initWithFrame:self.view.bounds];
    gl.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:gl];
    gl.mtkView.delegate = gl;
    gl.userInteractionEnabled = YES;
}
@end

@implementation VTAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    [VTConfig.shared load];

    VTHUDWindow *w = [[VTHUDWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    w.windowLevel = UIWindowLevelAlert + 1200;
    w.backgroundColor = UIColor.clearColor;
    w.rootViewController = [VTOverlayController new];
    w.hidden = NO;
    self.window = w;
    [w makeKeyAndVisible];

    UIViewController *host = w.rootViewController;
    VTMenuPanel *panel = [[VTMenuPanel alloc] initWithTitle:@"VanTap"
                                          maxVisibleSwitches:12
                                                   menuWidth:278];
    panel.center = CGPointMake(UIScreen.mainScreen.bounds.size.width / 2, 240);
    [host.view addSubview:panel];
    return YES;
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    [VTConfig.shared save];
}
@end
