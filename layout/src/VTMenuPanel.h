// VTMenuPanel.h — recovered HUD panel (was SUB_245313219)
#import <UIKit/UIKit.h>

@interface VTMenuPanel : UIView
@property (nonatomic, copy)   NSString *menuTitle;
@property (nonatomic, copy)   NSString *headerText;
@property (nonatomic, copy)   NSString *footerText;
@property (nonatomic, assign) CGPoint   lastMenuLocation;
@property (nonatomic, readonly) NSInteger tabIndex;
@property (nonatomic, readonly) NSMutableArray<NSString *> *tabTitles;

- (instancetype)initWithTitle:(NSString *)title
           maxVisibleSwitches:(int)maxVisibleSwitches
                    menuWidth:(CGFloat)menuWidth;

- (void)addTab:(NSString *)title;
- (void)addSwitch:(NSString *)title initial:(BOOL)on;
- (void)addSlider:(NSString *)title minimum:(float)min maximum:(float)max value:(float *)value;

- (void)switchToggled:(UISwitch *)sender;
- (void)sliderChanged:(UISlider *)sender;
- (void)changeIndex:(NSInteger)delta;
- (void)handleTap:(UITapGestureRecognizer *)tap;
- (void)menuDragged:(UIPanGestureRecognizer *)pan;
@end
