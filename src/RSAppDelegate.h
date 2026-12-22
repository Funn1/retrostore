#import <UIKit/UIKit.h>

@interface RSAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) UINavigationController *homeNav;
@property (nonatomic, strong) UINavigationController *catNav;
@property (nonatomic, strong) UINavigationController *installedNav;
@property (nonatomic, strong) UITabBarController *tabBar;
@property (nonatomic, retain) UINavigationController *setNav;
@end
