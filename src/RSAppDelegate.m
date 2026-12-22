#import "RSAppDelegate.h"
#import "RSHomeVC.h"
#import "RSCategoriesVC.h"
#import "RSInstalledVC.h"
#import "RSThemeSettingsVC.h"
#import "RSTheme.h"
#import "RSDataStore.h"

@implementation RSAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    [RSTheme applyAppearance];

    // Маркер сборки: по нему в логе видно, какая версия стоит на телефоне
    NSLog(@"RetroStore: delegate-start-marker-31");
    NSLog(@"RetroStore build: git %s", RS_BUILD_ID);

    RSHomeVC *home = [[RSHomeVC alloc] init];
    home.title = @"Обзор";

    RSCategoriesVC *cats = [[RSCategoriesVC alloc] init];
    cats.title = @"Категории";

    RSInstalledVC *installed = [[RSInstalledVC alloc] init];
    installed.title = @"Установленные";

    RSThemeSettingsVC *settings = [[RSThemeSettingsVC alloc] init];
    settings.title = @"Настройки";

    self.homeNav = [[UINavigationController alloc] initWithRootViewController:home];
    self.catNav  = [[UINavigationController alloc] initWithRootViewController:cats];
    self.installedNav = [[UINavigationController alloc] initWithRootViewController:installed];
    self.setNav  = [[UINavigationController alloc] initWithRootViewController:settings];
    [home release];
    [cats release];
    [installed release];
    [settings release];

    self.tabBar = [[UITabBarController alloc] init];
    self.tabBar.viewControllers = [NSArray arrayWithObjects:
                                   self.homeNav, self.catNav,
                                   self.installedNav, self.setNav, nil];

    [self rebuildTabItems];
    [self styleBarsNow];

    self.window.rootViewController = self.tabBar;
    [self.window makeKeyAndVisible];

    // Смена темы: перекрашиваем всё, включая иконки вкладок
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];

    // Запуск загрузки каталога — стор уведомит UI через RSCatalogUpdatedNotification
    [RSDataStore loadCatalogWithCompletion:nil];

    return YES;
}

// Корневые экраны стеков (не topViewController — тот уезжает при переходах вглубь)
- (void)rebuildTabItems {
    UIViewController *home      = [[self.homeNav      viewControllers] objectAtIndex:0];
    UIViewController *cats      = [[self.catNav       viewControllers] objectAtIndex:0];
    UIViewController *installed = [[self.installedNav viewControllers] objectAtIndex:0];
    UIViewController *settings  = [[self.setNav       viewControllers] objectAtIndex:0];

    UITabBarItem *t1 = [[UITabBarItem alloc] initWithTitle:@"Обзор" image:[RSTheme iconHome] tag:0];
    home.tabBarItem = t1;
    [t1 release];

    UITabBarItem *t2 = [[UITabBarItem alloc] initWithTitle:@"Категории" image:[RSTheme iconGrid] tag:1];
    cats.tabBarItem = t2;
    [t2 release];

    UITabBarItem *t3 = [[UITabBarItem alloc] initWithTitle:@"Установленные"
                                                     image:[RSTheme iconInstalled] tag:2];
    installed.tabBarItem = t3;
    [t3 release];

    UITabBarItem *t4 = [[UITabBarItem alloc] initWithTitle:@"Настройки" image:[RSTheme iconGear] tag:3];
    settings.tabBarItem = t4;
    [t4 release];
}

// Прямая перекраска живых панелей: на iOS 6 appearance-прокси
// не всегда применяет изменения к уже созданным объектам,
// а прямые свойства работают всегда
- (void)styleBarsNow {
    UIColor *classicBlue = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    BOOL modern = [RSTheme isModern];

    // На iOS 6 заголовки панелей читают только ключи UITextAttribute*,
    // NSForegroundColorAttributeName они молча игнорируют — оттого и «сливался» текст
    NSDictionary *titleAttrs = [NSDictionary dictionaryWithObject:
                                [UIColor whiteColor]
                                forKey:UITextAttributeTextColor];

    NSArray *navs = [NSArray arrayWithObjects:
                     self.homeNav, self.catNav, self.installedNav, self.setNav, nil];
    for (UINavigationController *n in navs) {
        UINavigationBar *bar = n.navigationBar;
        if (modern) {
            [bar setBackgroundImage:[RSTheme solidImageWithColor:[RSTheme accentColor]]
                     forBarMetrics:UIBarMetricsDefault];
            bar.tintColor = [UIColor whiteColor];
        } else {
            [bar setBackgroundImage:nil forBarMetrics:UIBarMetricsDefault];
            bar.tintColor = classicBlue;
        }
        [bar setTitleTextAttributes:titleAttrs];
    }

    // Кнопки навбара в Flat: белые кнопки с белым текстом не читаются.
    // В Flat текст кнопок — тёмный. В классике сбрасываем на системный.
    // appearance покрывает кнопки, созданные ПОСЛЕ этой установки
    // (будущие push-переходы), прямой проход ниже — уже существующие.
    NSDictionary *buttonAttrs = nil;
    if (modern) {
        buttonAttrs = [NSDictionary dictionaryWithObject:
                       [UIColor colorWithWhite:0.10 alpha:1.0]
                       forKey:UITextAttributeTextColor];
    }
    [[UIBarButtonItem appearance] setTitleTextAttributes:buttonAttrs
                                                forState:UIControlStateNormal];

    for (UINavigationController *n in navs) {
        for (UIViewController *vc in [n viewControllers]) {
            UINavigationItem *item = vc.navigationItem;
            if (!item) continue;

            for (UIBarButtonItem *b in [item leftBarButtonItems]) {
                [b setTitleTextAttributes:buttonAttrs forState:UIControlStateNormal];
            }
            for (UIBarButtonItem *b in [item rightBarButtonItems]) {
                [b setTitleTextAttributes:buttonAttrs forState:UIControlStateNormal];
            }
            if (item.backBarButtonItem) {
                [item.backBarButtonItem setTitleTextAttributes:buttonAttrs
                                                      forState:UIControlStateNormal];
            }
        }
    }

    UITabBar *bar = self.tabBar.tabBar;
    if (modern) {
        [bar setBackgroundImage:[RSTheme solidImageWithColor:[UIColor whiteColor]]];
        bar.tintColor = [RSTheme accentColor];
        bar.selectedImageTintColor = [RSTheme accentColor];
    } else {
        [bar setBackgroundImage:nil];
        bar.tintColor = classicBlue;
        bar.selectedImageTintColor = classicBlue;
    }
}

- (void)themeChanged:(NSNotification *)n {
    [RSTheme applyAppearance];
    [self rebuildTabItems];
    [self styleBarsNow];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_homeNav release];
    [_catNav release];
    [_installedNav release];
    [_setNav release];
    [_tabBar release];
    [_window release];
    [super dealloc];
}

@end
