#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static char WGNavKey, WGBackdropKey;

static UIVisualEffect *WGPanelEffect(void) {
    if (UIAccessibilityIsReduceTransparencyEnabled()) return nil;
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 260000
    if (@available(iOS 26.0, *)) {
        return [UIGlassEffect effectWithStyle:UIGlassEffectStyleRegular];
    }
#endif
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial];
}

static UIView *WGPanel(CGRect frame, CGFloat radius) {
    UIVisualEffect *effect = WGPanelEffect();
    UIView *v = effect ? [[UIVisualEffectView alloc] initWithEffect:effect] : [UIView new];
    v.frame = frame;
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.userInteractionEnabled = NO;
    v.accessibilityElementsHidden = YES;
    v.layer.cornerRadius = radius;
    v.layer.cornerCurve = kCACornerCurveContinuous;
    v.clipsToBounds = YES;
    if (!effect) v.backgroundColor = UIColor.secondarySystemBackgroundColor;
    v.layer.borderWidth = 0.65;
    v.layer.borderColor = [UIColor.whiteColor colorWithAlphaComponent:0.32].CGColor;
    return v;
}

static void WGBar(UIBarAppearance *style) {
    BOOL opaque = UIAccessibilityIsReduceTransparencyEnabled();
    style.backgroundImage = nil;
    style.backgroundEffect = opaque ? nil : [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial];
    style.backgroundColor = opaque ? UIColor.secondarySystemBackgroundColor : UIColor.clearColor;
    style.shadowColor = UIColor.clearColor;
}

static void WGNavigation(UINavigationItem *item, UINavigationBar *bar, BOOL active) {
    if (!bar || bar.topItem != item) return;
    // Only this navigation item owns the override. Other pages keep their own styles.
    if (!active || objc_getAssociatedObject(item, &WGNavKey)) return;
    UINavigationBarAppearance *style = [item.standardAppearance copy] ?: [bar.standardAppearance copy];
    WGBar(style);
    item.standardAppearance = style;
    item.compactAppearance = style;
    item.scrollEdgeAppearance = style;
    item.compactScrollEdgeAppearance = style;
    objc_setAssociatedObject(item, &WGNavKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void WGTabs(UITabBarController *tabs) {
    if (!tabs || !tabs.isViewLoaded || tabs.viewControllers.count != 4) return;
    UITabBar *bar = tabs.tabBar;
    if (bar.hidden || objc_getAssociatedObject(bar, &WGBackdropKey)) return;
    UITabBarAppearance *style = [bar.standardAppearance copy];
    WGBar(style);
    for (UITabBarItemAppearance *layout in @[style.stackedLayoutAppearance, style.inlineLayoutAppearance, style.compactInlineLayoutAppearance]) {
        layout.selected.iconColor = UIColor.systemBlueColor;
        NSMutableDictionary *text = [layout.selected.titleTextAttributes mutableCopy] ?: [NSMutableDictionary dictionary];
        text[NSForegroundColorAttributeName] = UIColor.systemBlueColor;
        layout.selected.titleTextAttributes = text;
    }
    bar.standardAppearance = style;
    bar.scrollEdgeAppearance = style;
    bar.tintColor = UIColor.systemBlueColor;
    objc_setAssociatedObject(bar, &WGBackdropKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void WGInput(UIView *input, UIView *root) {
    UIView *host = input.superview;
    if (!host || host == root || objc_getAssociatedObject(host, &WGBackdropKey)) return;
    if ([host isKindOfClass:UIScrollView.class] || [host isKindOfClass:UIVisualEffectView.class]) return;
    if (host.bounds.size.height < 30 || host.bounds.size.height > 125 || input.bounds.size.width < 90) return;
    if (CGRectGetMidY([input convertRect:input.bounds toView:root]) < CGRectGetHeight(root.bounds)*0.42) return;
    for (UIView *v = host; v && v != root; v = v.superview) {
        if ([v isKindOfClass:UITableViewCell.class] || [v isKindOfClass:UICollectionViewCell.class] || [v isKindOfClass:UISearchBar.class]) return;
    }
    UIView *panel = WGPanel(host.bounds, MIN(23, host.bounds.size.height/2));
    host.backgroundColor = UIColor.clearColor;
    input.backgroundColor = UIColor.clearColor;
    [host insertSubview:panel atIndex:0];
    objc_setAssociatedObject(host, &WGBackdropKey, panel, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void WGProfile(UITableView *table) {
    for (UITableViewCell *cell in table.visibleCells) {
        if (cell.backgroundView || cell.backgroundConfiguration || objc_getAssociatedObject(cell, &WGBackdropKey)) continue;
        UIView *wrapper = [[UIView alloc] initWithFrame:cell.bounds];
        wrapper.userInteractionEnabled = NO;
        [wrapper addSubview:WGPanel(CGRectInset(wrapper.bounds, 5, 1.5), 14)];
        cell.backgroundColor = UIColor.clearColor;
        cell.backgroundView = wrapper;
        objc_setAssociatedObject(cell, &WGBackdropKey, wrapper, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static void WGApply(UIViewController *page) {
    UITabBarController *tabs = [page isKindOfClass:UITabBarController.class] ? (UITabBarController *)page : page.tabBarController;
    WGTabs(tabs);
    NSString *name = NSStringFromClass(page.class);
    BOOL chat = [name containsString:@"MsgContentViewController"] || [name hasSuffix:@"ChatViewController"];
    BOOL profile = [name hasSuffix:@"MoreViewController"] || [name hasSuffix:@"PersonalCenterViewController"] || [name hasSuffix:@"MyProfileViewController"] || [name hasSuffix:@"MineViewController"];
    if ((!chat && !profile) || !page.viewIfLoaded.window) return;
    WGNavigation(page.navigationItem, page.navigationController.navigationBar, YES);
    UIView *root = page.view;
    NSMutableArray<UIView *> *stack = [NSMutableArray arrayWithObject:root];
    for (NSUInteger count = 0; stack.count && count < 600; count++) {
        UIView *v = stack.lastObject;
        [stack removeLastObject];
        if (v.hidden || v.alpha < 0.01) continue;
        if ([v isKindOfClass:UITableView.class]) {
            if (profile) WGProfile((UITableView *)v);
            continue;
        }
        if ([v isKindOfClass:UICollectionView.class]) continue;
        if (chat && [v isKindOfClass:UITextView.class]) {
            UITextView *input = (UITextView *)v;
            if (input.editable && !input.secureTextEntry) WGInput(v, root);
            continue;
        }
        if (chat && [v isKindOfClass:UITextField.class]) {
            UITextField *input = (UITextField *)v;
            if (input.enabled && !input.secureTextEntry) WGInput(v, root);
            continue;
        }
        [stack addObjectsFromArray:v.subviews];
    }
}

@implementation UIViewController (WXLG8081Appearance)
- (void)wxlg8081_didAppear:(BOOL)animated {
    [self wxlg8081_didAppear:animated];
    WGApply(self);
}
@end

__attribute__((constructor)) static void WGStart(void) {
    @autoreleasepool {
        NSBundle *bundle = NSBundle.mainBundle;
        if (![bundle.bundleIdentifier isEqualToString:@"com.tencent.xin"] ||
            ![[bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] isEqualToString:@"8.0.81"]) return;
        Method original = class_getInstanceMethod(UIViewController.class, @selector(viewDidAppear:));
        Method themed = class_getInstanceMethod(UIViewController.class, @selector(wxlg8081_didAppear:));
        if (original && themed) method_exchangeImplementations(original, themed);
    }
}
