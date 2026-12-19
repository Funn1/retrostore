#import "RSAppDelegate.h"
#import "RSHomeVC.h"
#import "RSCategoriesVC.h"
#import "RSThemeSettingsVC.h"
#import "RSTheme.h"

// Иконки вкладок рисуются кодом в цвете активной темы
static UIImage *RSDrawHouseIcon(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, color.CGColor);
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

static UIImage *RSDrawGridIcon(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, color.CGColor);
    CGContextFillRect(c, CGRectMake(4, 4, 10, 10));
    CGContextFillRect(c, CGRectMake(16, 4, 10, 10));
    CGContextFillRect(c, CGRectMake(4, 16, 10, 10));
    CGContextFillRect(c, CGRectMake(16, 16, 10, 10));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *RSDrawGearIcon(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, color.CGColor);

    int i;
    for (i = 0; i < 8; i++) {
        float a = i * M_PI / 4.0f;
        float x = 15.0f + 12.0f * cosf(a);
        float y = 15.0f + 12.0f * sinf(a);
        CGContextFillRect(c, CGRectMake(x - 2.5f, y - 2.5f, 5.0f, 5.0f));
    }
    CGContextFillEllipseInRect(c, CGRectMake(6, 6, 18, 18));

    CGContextSetBlendMode(c, kCGBlendModeClear);
    CGContextFillEllipseInRect(c, CGRectMake(12, 12, 6, 6));
    CGContextSetBlendMode(c, kCGBlendModeNormal);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIColor *RSIconColor(void) {
    return [RSTheme isModern]
        ? [UIColor colorWithWhite:0.25 alpha:1.0]
        : [UIColor whiteColor];
}

@implementation RSAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    [RSTheme applyAppearance];

    RSHomeVC *home = [[RSHomeVC alloc] init];
    home.title = @"Обзор";

    RSCategoriesVC *cats = [[RSCategoriesVC alloc] init];
    cats.title = @"Категории";

    RSThemeSettingsVC *settings = [[RSThemeSettingsVC alloc] init];
    settings.title = @"Настройки";

    self.homeNav = [[UINavigationController alloc] initWithRootViewController:home];
    self.catNav  = [[UINavigationController alloc] initWithRootViewController:cats];
    self.setNav  = [[UINavigationController alloc] initWithRootViewController:settings];
    [home release];
    [cats release];
    [settings release];

    self.tabBar = [[UITabBarController alloc] init];
    self.tabBar.viewControllers = [NSArray arrayWithObjects:self.homeNav, self.catNav, self.setNav, nil];

    [self rebuildTabItems];

    self.window.rootViewController = self.tabBar;
    [self.window makeKeyAndVisible];

    // Смена темы: перекрашиваем всё сразу, включая иконки вкладок
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];

    return YES;
}

// Пересоздаём элементы вкладок в цвете активной темы — вызывается на смене темы.
// Берём именно корневой экран стека (первый в viewControllers), а не topViewController:
// тот меняется при переходах вглубь, и иконка уехала бы не на тот экран
- (void)rebuildTabItems {
    UIViewController *home     = [[self.homeNav viewControllers] objectAtIndex:0];
    UIViewController *cats      = [[self.catNav  viewControllers] objectAtIndex:0];
    UIViewController *settings  = [[self.setNav  viewControllers] objectAtIndex:0];

    UITabBarItem *t1 = [[UITabBarItem alloc] initWithTitle:@"Обзор" image:RSDrawHouseIcon(RSIconColor()) tag:0];
    home.tabBarItem = t1;
    [t1 release];

    UITabBarItem *t2 = [[UITabBarItem alloc] initWithTitle:@"Категории" image:RSDrawGridIcon(RSIconColor()) tag:1];
    cats.tabBarItem = t2;
    [t2 release];

    UITabBarItem *t3 = [[UITabBarItem alloc] initWithTitle:@"Настройки" image:RSDrawGearIcon(RSIconColor()) tag:2];
    settings.tabBarItem = t3;
    [t3 release];
}

- (void)themeChanged:(NSNotification *)n {
    [RSTheme applyAppearance];
    [self rebuildTabItems];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_homeNav release];
    [_catNav release];
    [_setNav release];
    [_tabBar release];
    [_window release];
    [super dealloc];
}

@end
