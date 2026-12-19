#import "RSAppDelegate.h"
#import "RSHomeVC.h"
#import "RSCategoriesVC.h"
#import "RSThemeSettingsVC.h"
#import "RSTheme.h"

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

static UIImage *RSDrawGearIcon(void) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, [UIColor blackColor].CGColor);

    // Внешний круг шестерёнки с восемью зубьями
    int i;
    for (i = 0; i < 8; i++) {
        float a = i * M_PI / 4.0f;
        float x = 15.0f + 12.0f * cosf(a);
        float y = 15.0f + 12.0f * sinf(a);
        CGContextFillRect(c, CGRectMake(x - 2.5f, y - 2.5f, 5.0f, 5.0f));
    }
    CGContextFillEllipseInRect(c, CGRectMake(6, 6, 18, 18));

    // Дырка в центре — рисуем её цветом фона, поверх уже готового круга
    CGContextSetFillColorWithColor(c, [UIColor clearColor].CGColor);
    CGContextSetBlendMode(c, kCGBlendModeClear);
    CGContextFillEllipseInRect(c, CGRectMake(12, 12, 6, 6));
    CGContextSetBlendMode(c, kCGBlendModeNormal);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation RSAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    // Тема применяется до показа окна — навбары и таббар красятся сразу верно
    [RSTheme applyAppearance];

    RSHomeVC *home = [[RSHomeVC alloc] init];
    home.title = @"Обзор";

    RSCategoriesVC *cats = [[RSCategoriesVC alloc] init];
    cats.title = @"Категории";

    RSThemeSettingsVC *settings = [[RSThemeSettingsVC alloc] init];
    settings.title = @"Настройки";

    UITabBarItem *t1 = [[UITabBarItem alloc] initWithTitle:@"Обзор" image:RSDrawHouseIcon() tag:0];
    home.tabBarItem = t1;
    [t1 release];

    UITabBarItem *t2 = [[UITabBarItem alloc] initWithTitle:@"Категории" image:RSDrawGridIcon() tag:1];
    cats.tabBarItem = t2;
    [t2 release];

    UITabBarItem *t3 = [[UITabBarItem alloc] initWithTitle:@"Настройки" image:RSDrawGearIcon() tag:2];
    settings.tabBarItem = t3;
    [t3 release];

    self.homeNav = [[UINavigationController alloc] initWithRootViewController:home];
    self.catNav  = [[UINavigationController alloc] initWithRootViewController:cats];
    self.setNav  = [[UINavigationController alloc] initWithRootViewController:settings];
    [home release];
    [cats release];
    [settings release];

    self.tabBar = [[UITabBarController alloc] init];
    self.tabBar.viewControllers = [NSArray arrayWithObjects:self.homeNav, self.catNav, self.setNav, nil];

    self.window.rootViewController = self.tabBar;
    [self.window makeKeyAndVisible];

    // Навбары красим цветом активной темы
    [self.homeNav.navigationBar setTintColor:[RSTheme navTintColor]];
    [self.catNav.navigationBar setTintColor:[RSTheme navTintColor]];
    [self.setNav.navigationBar setTintColor:[RSTheme navTintColor]];

    return YES;
}

- (void)dealloc {
    [_homeNav release];
    [_catNav release];
    [_setNav release];
    [_tabBar release];
    [_window release];
    [super dealloc];
}

@end
