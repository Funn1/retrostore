#import "RSAppDelegate.h"
#import "RSHomeVC.h"
#import "RSCategoriesVC.h"

@implementation RSAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    RSHomeVC *home = [[RSHomeVC alloc] init];
    home.title = @"Обзор";

    RSCategoriesVC *cats = [[RSCategoriesVC alloc] init];
    cats.title = @"Категории";

    self.homeNav = [[UINavigationController alloc] initWithRootViewController:home];
    self.catNav  = [[UINavigationController alloc] initWithRootViewController:cats];

    self.tabBar = [[UITabBarController alloc] init];
    self.tabBar.viewControllers = [NSArray arrayWithObjects:self.homeNav, self.catNav, nil];
    self.tabBar.tabBar.tintColor = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];

    self.window.rootViewController = self.tabBar;
    [self.window makeKeyAndVisible];

    UIColor *navColor = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    [self.homeNav.navigationBar setTintColor:navColor];
    [self.catNav.navigationBar setTintColor:navColor];

    return YES;
}

@end
