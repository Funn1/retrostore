#import "RSAppDelegate.h"
#import "RSHomeVC.h"
#import "RSCategoriesVC.h"
#import "RSThemeSettingsVC.h"
#import "RSTheme.h"

#pragma mark - Иконки вкладок: два стиля — классика (заливка) и Flat (контур)

static UIImage *RSDrawHouseIcon(UIColor *color, BOOL flat) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();

    CGContextMoveToPoint(c, 15, 3);
    CGContextAddLineToPoint(c, 28, 14);
    CGContextAddLineToPoint(c, 25, 14);
    CGContextAddLineToPoint(c, 25, 27);
    CGContextAddLineToPoint(c, 5, 27);
    CGContextAddLineToPoint(c, 5, 14);
    CGContextAddLineToPoint(c, 2, 14);
    CGContextClosePath(c);

    if (flat) {
        // Flat: контурный домик с закруглёнными стыками
        CGContextSetStrokeColorWithColor(c, color.CGColor);
        CGContextSetLineWidth(c, 2.5);
        CGContextSetLineJoin(c, kCGLineJoinRound);
        CGContextSetLineCap(c, kCGLineCapRound);
        CGContextStrokePath(c);
    } else {
        // Классика: сплошная заливка, как в iOS 6
        CGContextSetFillColorWithColor(c, color.CGColor);
        CGContextFillPath(c);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *RSDrawGridIcon(UIColor *color, BOOL flat) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();

    if (flat) {
        // Flat: четыре рамки с закруглёнными углами
        CGContextSetStrokeColorWithColor(c, color.CGColor);
        CGContextSetLineWidth(c, 2.5);
        CGContextSetLineCap(c, kCGLineCapRound);
        CGContextStrokeRect(c, CGRectMake(5, 5, 9, 9));
        CGContextStrokeRect(c, CGRectMake(16, 5, 9, 9));
        CGContextStrokeRect(c, CGRectMake(5, 16, 9, 9));
        CGContextStrokeRect(c, CGRectMake(16, 16, 9, 9));
    } else {
        CGContextSetFillColorWithColor(c, color.CGColor);
        CGContextFillRect(c, CGRectMake(4, 4, 10, 10));
        CGContextFillRect(c, CGRectMake(16, 4, 10, 10));
        CGContextFillRect(c, CGRectMake(4, 16, 10, 10));
        CGContextFillRect(c, CGRectMake(16, 16, 10, 10));
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *RSDrawGearIcon(UIColor *color, BOOL flat) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();

    if (flat) {
        // Flat: кольцо, точка в центре и короткие зубья
        CGContextSetStrokeColorWithColor(c, color.CGColor);
        CGContextSetLineWidth(c, 2.5);
        CGContextAddEllipseInRect(c, CGRectMake(8.5, 8.5, 13, 13));
        CGContextStrokePath(c);

        CGContextSetFillColorWithColor(c, color.CGColor);
        int i;
        for (i = 0; i < 8; i++) {
            float a = i * M_PI / 4.0f;
            float x = 15.0f + 12.0f * cosf(a);
            float y = 15.0f + 12.0f * sinf(a);
            CGContextFillRect(c, CGRectMake(x - 2.0f, y - 2.0f, 4.0f, 4.0f));
        }
        CGContextFillEllipseInRect(c, CGRectMake(12.75, 12.75, 4.5, 4.5));
    } else {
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
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// Цвет иконок вкладок: классика — белые на синей панели, Flat — тёмные на белой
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

    // Смена темы: перекрашиваем всё, включая иконки вкладок
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];

    return YES;
}

// Берём корневой экран стека (первый в viewControllers), а не topViewController:
// тот меняется при переходах вглубь, и иконка уехала бы не на тот экран
- (void)rebuildTabItems {
    UIViewController *home    = [[self.homeNav viewControllers] objectAtIndex:0];
    UIViewController *cats    = [[self.catNav  viewControllers] objectAtIndex:0];
    UIViewController *settings = [[self.setNav  viewControllers] objectAtIndex:0];

    BOOL flat = [RSTheme isModern];
    UIColor *col = RSIconColor();

    UITabBarItem *t1 = [[UITabBarItem alloc] initWithTitle:@"Обзор" image:RSDrawHouseIcon(col, flat) tag:0];
    home.tabBarItem = t1;
    [t1 release];

    UITabBarItem *t2 = [[UITabBarItem alloc] initWithTitle:@"Категории" image:RSDrawGridIcon(col, flat) tag:1];
    cats.tabBarItem = t2;
    [t2 release];

    UITabBarItem *t3 = [[UITabBarItem alloc] initWithTitle:@"Настройки" image:RSDrawGearIcon(col, flat) tag:2];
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
