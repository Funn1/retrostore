#import "RSTheme.h"

NSString * const RSThemeChangedNotification = @"RSThemeChanged";

static NSString * const RSThemeKey = @"RSThemeKind";

@implementation RSTheme

+ (NSInteger)current {
    NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:RSThemeKey];
    if (v != RSThemeKindClassic && v != RSThemeKindFlat) v = RSThemeKindClassic;
    return v;
}

+ (void)setCurrent:(NSInteger)t {
    if (t != RSThemeKindClassic && t != RSThemeKindFlat) t = RSThemeKindClassic;
    [[NSUserDefaults standardUserDefaults] setInteger:t forKey:RSThemeKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (BOOL)isModern {
    // «Не-классическая» тема; сейчас это Flat
    return [self current] == RSThemeKindFlat;
}

+ (UIColor *)accentColor {
    if ([self isModern]) {
        // Flat: чистый яркий синий без градиентов
        return [UIColor colorWithRed:0.13 green:0.55 blue:0.95 alpha:1.0];
    }
    return [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0]; // классический синий
}

+ (UIColor *)pageBackground {
    if ([self isModern]) {
        return [UIColor colorWithRed:0.95 green:0.95 blue:0.97 alpha:1.0]; // светло-серый лист
    }
    return [UIColor whiteColor];
}

+ (UIColor *)primaryText {
    if ([self isModern]) {
        return [UIColor colorWithWhite:0.10 alpha:1.0]; // почти чёрный — читается на любом фоне
    }
    return [UIColor colorWithWhite:0.3 alpha:1.0];
}

+ (UIColor *)secondaryText {
    if ([self isModern]) {
        return [UIColor colorWithWhite:0.45 alpha:1.0];
    }
    return [UIColor colorWithWhite:0.35 alpha:1.0];
}

+ (UIImage *)solidImageWithColor:(UIColor *)color {
    CGRect rect = CGRectMake(0, 0, 1, 1);
    UIGraphicsBeginImageContextWithOptions(rect.size, NO, 0);
    [color setFill];
    UIRectFill(rect);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (void)applyAppearance {
    BOOL flat = [self isModern];
    UIColor *classicBlue = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];

    // Шапки. В Flat — белая полоса (фон задаём картинкой,
    // тогда оттенок красит только кнопки) и тёмный заголовок.
    UINavigationBar *nb = [UINavigationBar appearance];
    if (flat) {
        [nb setBackgroundImage:[self solidImageWithColor:[UIColor whiteColor]]
                 forBarMetrics:UIBarMetricsDefault];
        nb.tintColor = [self accentColor];
        [nb setTitleTextAttributes:[NSDictionary dictionaryWithObject:
                                    [UIColor colorWithWhite:0.10 alpha:1.0]
                                    forKey:NSForegroundColorAttributeName]];
    } else {
        // Возвращаем системный вид iOS 6
        [nb setBackgroundImage:nil forBarMetrics:UIBarMetricsDefault];
        nb.tintColor = classicBlue;
        [nb setTitleTextAttributes:[NSDictionary dictionaryWithObject:
                                    [UIColor whiteColor]
                                    forKey:NSForegroundColorAttributeName]];
    }

    // Нижняя панель. В Flat — белая с плоскими синими иконками.
    UITabBar *tb = [UITabBar appearance];
    if (flat) {
        [tb setBackgroundImage:[self solidImageWithColor:[UIColor whiteColor]]];
        tb.tintColor = [self accentColor];
        tb.selectedImageTintColor = [self accentColor];
    } else {
        [tb setBackgroundImage:nil];
        tb.tintColor = classicBlue;
        tb.selectedImageTintColor = classicBlue;
    }
}

@end
