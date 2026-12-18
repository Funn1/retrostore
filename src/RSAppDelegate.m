#import "RSAppDelegate.h"
#import "RSHomeVC.h"
#import "RSCategoriesVC.h"

static UIImage *RSDrawHouseIcon(void) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, [UIColor blackColor].CGColor);
    CGContextMoveToPoint(c, 15, 3);
    CGContextAddLineToPoint(c, 28, 14);
    CGContextAddLineToPoint(c, 25, 14);
    CGContextAddLineToPoint(c, 25, 27);
    CGContextAddLineToPoint(c, 5, 27);
    CGContextAddLineToPoint(c, 5, 14);
    CGContextAddLineToPoint(c, 2, 14);
    CGContextClosePath(c);
    CGContextFillPath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *RSDrawGridIcon(void) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, [UIColor blackColor].CGColor);
    CGContextFillRect(c, CGRectMake(4, 4, 10, 10));
    CGContextFillRect(c, CGRectMake(16, 4, 10, 10));
    CGContextFillRect(c, CGRectMake(4, 16, 10, 10));
    CGContextFillRect(c, CGRectMake(16, 16, 10, 10));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation RSAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    RSHomeVC *home = [[RSHomeVC alloc] init];
    home.title = @"Обзор";

    RSCategoriesVC *cats = [[RSCategoriesVC alloc] init];
    cats.title = @"Категории";

    UITabBarItem *t1 = [[UITabBarItem alloc] initWithTitle:@"Обзор" image:RSDrawHouseIcon() tag:0];
    home.tabBarItem = t1;
    [t1 release];

    UITabBarItem *t2 = [[UITabBarItem alloc] initWithTitle:@"Категории" image:RSDrawGridIcon() tag:1];
    cats.tabBarItem = t2;
    [t2 release];

    self.homeNav = [[UINavigationController alloc] initWithRootViewController:home];
    self.catNav  = [[UINavigationController alloc] initWithRootViewController:cats];
    [home release];
    [cats release];

    self.tabBar = [[UITabBarController alloc] init];
    self.tabBar.viewControllers = [NSArray arrayWithObjects:self.homeNav, self.catNav, nil];

    self.window.rootViewController = self.tabBar;
    [self.window makeKeyAndVisible];

    UIColor *navColor = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    [self.homeNav.navigationBar setTintColor:navColor];
    [self.catNav.navigationBar setTintColor:navColor];

    return YES;
}

- (void)dealloc {
    [_homeNav release];
    [_catNav release];
    [_tabBar release];
    [_window release];
    [super dealloc];
}

@end
