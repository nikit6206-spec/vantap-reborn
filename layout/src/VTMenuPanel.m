// VTMenuPanel.m — HUD menu: same structure as the recovered VanTap panel
// (menuTitle / header / footer, draggable header, switches, sliders, tabs)
#import "VTMenuPanel.h"
#import "VTConfig.h"

static NSString *const kVTAccent = @"#22D3A6";

@interface VTMenuPanel () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIView      *head;
@property (nonatomic, strong) UILabel     *titleLabel;
@property (nonatomic, strong) UIView      *tabsView;
@property (nonatomic, strong) UIScrollView *body;
@property (nonatomic, strong) UIView      *foot;
@property (nonatomic, strong) UILabel     *footerLabel;
@property (nonatomic, strong) NSMutableArray<UIView *> *rows;
@property (nonatomic, assign) CGFloat      width;
@property (nonatomic, assign) int          maxVisible;
@end

@implementation VTMenuPanel

- (instancetype)initWithTitle:(NSString *)title
           maxVisibleSwitches:(int)maxVisibleSwitches
                    menuWidth:(CGFloat)menuWidth {
    if (!(self = [super initWithFrame:CGRectMake(0, 0, menuWidth, 100)])) return nil;

    _width = menuWidth;
    _maxVisible = maxVisibleSwitches;
    _rows = [NSMutableArray new];
    _tabTitles = [NSMutableArray new];
    _menuTitle = [title copy];
    _lastMenuLocation = CGPointZero;

    self.backgroundColor = [UIColor colorWithWhite:0.07 alpha:0.92];
    self.layer.cornerRadius = 16;
    self.layer.borderWidth = 1;
    self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.08].CGColor;
    self.clipsToBounds = YES;

    [self buildChrome];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self
                                                                         action:@selector(menuDragged:)];
    pan.delegate = self;
    [_head addGestureRecognizer:pan];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                          action:@selector(handleTap:)];
    [_head addGestureRecognizer:tap];
    return self;
}

- (void)buildChrome {
    _head = [UIView new];
    _head.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_head];

    _titleLabel = [UILabel new];
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _titleLabel.text = _menuTitle;
    _titleLabel.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightBold];
    _titleLabel.textColor = [UIColor colorWithWhite:0.92 alpha:1];
    [_head addSubview:_titleLabel];

    _tabsView = [UIView new];
    _tabsView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_tabsView];

    _body = [UIScrollView new];
    _body.translatesAutoresizingMaskIntoConstraints = NO;
    _body.showsVerticalScrollIndicator = NO;
    [self addSubview:_body];

    _foot = [UIView new];
    _foot.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_foot];

    _footerLabel = [UILabel new];
    _footerLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _footerLabel.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];
    _footerLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1];
    [_foot addSubview:_footerLabel];

    [NSLayoutConstraint activateConstraints:@[
        [_head.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_head.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_head.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_head.heightAnchor constraintEqualToConstant:40],

        [_titleLabel.leadingAnchor constraintEqualToAnchor:_head.leadingAnchor constant:14],
        [_titleLabel.centerYAnchor constraintEqualToAnchor:_head.centerYAnchor],

        [_tabsView.topAnchor constraintEqualToAnchor:_head.bottomAnchor],
        [_tabsView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_tabsView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_tabsView.heightAnchor constraintEqualToConstant:36],

        [_body.topAnchor constraintEqualToAnchor:_tabsView.bottomAnchor],
        [_body.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_body.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_body.bottomAnchor constraintEqualToAnchor:_foot.topAnchor],

        [_foot.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_foot.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_foot.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_foot.heightAnchor constraintEqualToConstant:30],

        [_footerLabel.leadingAnchor constraintEqualToAnchor:_foot.leadingAnchor constant:14],
        [_footerLabel.centerYAnchor constraintEqualToAnchor:_foot.centerYAnchor],
    ]];

    _footerLabel.text = @"tap to toggle  ·  drag header";
}

- (void)setMenuTitle:(NSString *)menuTitle {
    _menuTitle = [menuTitle copy];
    _titleLabel.text = menuTitle;
}

- (void)addTab:(NSString *)title {
    [_tabTitles addObject:title];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightMedium];
    b.layer.cornerRadius = 9;
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.05];
    [_tabsView addSubview:b];
    [NSLayoutConstraint activateConstraints:@[
        [b.leadingAnchor constraintEqualToAnchor:_tabsView.leadingAnchor
                                        constant:10 + (_tabTitles.count - 1) * 88],
        [b.centerYAnchor constraintEqualToAnchor:_tabsView.centerYAnchor],
        [b.widthAnchor constraintEqualToConstant:82],
        [b.heightAnchor constraintEqualToConstant:26],
    ]];
}

- (void)addSwitch:(NSString *)title initial:(BOOL)on {
    UIView *row = [self makeRow:title];
    UISwitch *sw = [UISwitch new];
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    sw.on = on;
    sw.onTintColor = [UIColor colorWithRed:0.10 green:0.64 blue:0.50 alpha:1];
    sw.tag = _rows.count;
    [sw addTarget:self action:@selector(switchToggled:) forControlEvents:UIControlEventValueChanged];
    [row addSubview:sw];
    [sw.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12].active = YES;
    [sw.centerYAnchor constraintEqualToAnchor:row.centerYAnchor].active = YES;
    [_rows addObject:row];
    [_body addSubview:row];
    [self layoutRows];
}

- (void)addSlider:(NSString *)title minimum:(float)min maximum:(float)max value:(float *)value {
    UIView *row = [self makeRow:title];
    UISlider *sl = [UISlider new];
    sl.translatesAutoresizingMaskIntoConstraints = NO;
    sl.minimumValue = min;
    sl.maximumValue = max;
    sl.value = value ? *value : min;
    sl.tag = _rows.count;
    sl.minimumTrackTintColor = [UIColor colorWithRed:0.13 green:0.83 blue:0.65 alpha:1];
    [sl addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    [row addSubview:sl];
    [sl.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12].active = YES;
    [sl.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12].active = YES;
    [sl.centerYAnchor constraintEqualToAnchor:row.centerYAnchor].active = YES;
    [_rows addObject:row];
    [_body addSubview:row];
    [self layoutRows];
}

- (UIView *)makeRow:(NSString *)title {
    UIView *row = [UIView new];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    row.backgroundColor = [UIColor clearColor];
    UILabel *l = [UILabel new];
    l.translatesAutoresizingMaskIntoConstraints = NO;
    l.text = title;
    l.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    l.textColor = [UIColor colorWithWhite:0.88 alpha:1];
    [row addSubview:l];
    [l.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12].active = YES;
    [l.centerYAnchor constraintEqualToAnchor:row.centerYAnchor].active = YES;
    return row;
}

- (void)layoutRows {
    CGFloat y = 6;
    for (int i = 0; i < _rows.count; i++) {
        UIView *row = _rows[i];
        [NSLayoutConstraint activateConstraints:@[
            [row.leadingAnchor constraintEqualToAnchor:_body.leadingAnchor],
            [row.widthAnchor constraintEqualToConstant:_width],
            [row.heightAnchor constraintEqualToConstant:44],
        ]];
        row.frame = CGRectMake(0, y, _width, 44);
        row.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        y += 44;
    }
    _body.contentSize = CGSizeMake(_width, y + 6);
    // shrink panel to fit visible rows
    CGFloat bodyH = MIN(y + 6, _maxVisible * 44.0 + 12);
    self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, _width, 40 + 36 + bodyH + 30);
}

- (void)switchToggled:(UISwitch *)sender {
    NSUInteger idx = sender.tag;
    if (idx < _rows.count) {
        UILabel *l = _rows[idx].subviews.firstObject;
        [VTConfig.shared setBool:sender.isOn forKey:l.text];
    }
}

- (void)sliderChanged:(UISlider *)sender {
    NSUInteger idx = sender.tag;
    if (idx < _rows.count) {
        UILabel *l = _rows[idx].subviews.firstObject;
        [VTConfig.shared setFloat:sender.value forKey:l.text];
    }
}

- (void)changeIndex:(NSInteger)delta {
    NSInteger n = (NSInteger)_tabTitles.count;
    if (n == 0) return;
    _tabIndex = ((_tabIndex + delta) % n + n) % n;
}

- (void)handleTap:(UITapGestureRecognizer *)tap {
    (void)tap;
    [self changeIndex:1];
}

- (void)menuDragged:(UIPanGestureRecognizer *)pan {
    if (pan.state == UIGestureRecognizerStateBegan) {
        _lastMenuLocation = self.center;
    }
    CGPoint t = [pan translationInView:self.superview];
    self.center = CGPointMake(_lastMenuLocation.x + t.x, _lastMenuLocation.y + t.y);
    if (pan.state == UIGestureRecognizerStateEnded) {
        _lastMenuLocation = self.center;
    }
}
@end
