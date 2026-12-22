#import "RSAppDelegate.h"
#import "RSHomeVC.h"
#import "RSCategoriesVC.h"
#import "RSInstalledVC.h"
#import "RSSearchVC.h"
#import "RSThemeSettingsVC.h"
#import "RSTheme.h"
#import "RSLang.h"
#import "RSIcons.h"
#import "RSDataStore.h"

// Пятый стек (Поиск) держим в ivar — в .h свойство не добавляем,
// чтобы не трогать заголовочный файл
@interface RSAppDelegate ()
@end

@implementation RSAppDelegate {
    UINavigationController *_searchNav;
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    [RSTheme applyAppearance];

    // Маркер сборки: по нему в логе видно, какая версия стоит на телефоне
    NSLog(@"RetroStore: delegate-start-marker-32");
    NSLog(@"RetroStore build: git %s", RS_BUILD_ID);

    RSHomeVC *home = [[RSHomeVC alloc] init];
    home.title = RSSTR(@"Обзор", @"Home");

    RSCategoriesVC *cats = [[RSCategoriesVC alloc] init];
    cats.title = RSSTR(@"Категории", @"Categories");

    RSInstalledVC *installed = [[RSInstalledVC alloc] init];
    installed.title = RSSTR(@"Установленные", @"Installed");

    RSSearchVC *search = [[RSSearchVC alloc] init];
    search.title = RSSTR(@"Поиск", @"Search");

    RSThemeSettingsVC *settings = [[RSThemeSettingsVC alloc] init];
    settings.title = RSSTR(@"Настройки", @"Settings");

    self.homeNav = [[UINavigationController alloc] initWithRootViewController:home];
    self.catNav  = [[UINavigationController alloc] initWithRootViewController:cats];
    self.installedNav = [[UINavigationController alloc] initWithRootViewController:installed];
    _searchNav = [[UINavigationController alloc] initWithRootViewController:search];
    self.setNav  = [[UINavigationController alloc] initWithRootViewController:settings];
    [home release];
    [cats release];
    [installed release];
    [search release];
    [settings release];

    self.tabBar = [[UITabBarController alloc] init];
    self.tabBar.viewControllers = [NSArray arrayWithObjects:
                                   self.homeNav, self.catNav,
                                   self.installedNav, _searchNav,
                                   self.setNav, nil];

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
    UIViewController *search    = [[_searchNav        viewControllers] objectAtIndex:0];
    UIViewController *settings  = [[self.setNav       viewControllers] objectAtIndex:0];

    // Чёрные силуэты: iOS 6 сам красит невыбранные в серый,
    // а выбранную — в selectedImageTintColor из styleBarsNow
    UIColor *ic = [UIColor blackColor];

    // Подписи вкладок короткие: длинные слова iOS 6 сжимает мелким
    // шрифтом, и на узкой вкладке текст выглядит смазанным
    UITabBarItem *t1 = [[UITabBarItem alloc] initWithTitle:RSSTR(@"Обзор", @"Home") image:RSIconHome(ic) tag:0];
    home.tabBarItem = t1;
    [t1 release];

    UITabBarItem *t2 = [[UITabBarItem alloc] initWithTitle:RSSTR(@"Категории", @"Categories") image:RSIconGrid(ic) tag:1];
    cats.tabBarItem = t2;
    [t2 release];

    UITabBarItem *t3 = [[UITabBarItem alloc] initWithTitle:RSSTR(@"Установлено", @"Installed")
                                                     image:RSIconUpdates(ic) tag:2];
    installed.tabBarItem = t3;
    [t3 release];

    UITabBarItem *t4 = [[UITabBarItem alloc] initWithTitle:RSSTR(@"Поиск", @"Search") image:RSIconSearch(ic) tag:3];
    search.tabBarItem = t4;
    [t4 release];

    UITabBarItem *t5 = [[UITabBarItem alloc] initWithTitle:RSSTR(@"Настройки", @"Settings") image:RSIconGear(ic) tag:4];
    settings.tabBarItem = t5;
    [t5 release];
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
                     self.homeNav, self.catNav, self.installedNav, _searchNav, self.setNav, nil];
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
    [_searchNav release];
    [_setNav release];
    [_tabBar release];
    [_window release];
    [super dealloc];
}

@end
