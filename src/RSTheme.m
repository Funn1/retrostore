#import "RSTheme.h"

NSString * const RSThemeChangedNotification = @"RSThemeChanged";

static NSString * const RSThemeKey = @"RSThemeKind";

@implementation RSTheme

+ (NSInteger)current {
    NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:RSThemeKey];
    if (v != RSThemeKindClassic && v != RSThemeKindModern) v = RSThemeKindClassic;
    return v;
}

+ (void)setCurrent:(NSInteger)t {
    if (t != RSThemeKindClassic && t != RSThemeKindModern) t = RSThemeKindClassic;
    [[NSUserDefaults standardUserDefaults] setInteger:t forKey:RSThemeKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (BOOL)isModern {
    return [self current] == RSThemeKindModern;
}

+ (UIColor *)accentColor {
    if ([self isModern]) {
        return [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1.0]; // системный синий
    }
    return [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];   // классический синий
}

+ (UIColor *)pageBackground {
    if ([self isModern]) {
        return [UIColor colorWithRed:0.949 green:0.949 blue:0.969 alpha:1.0]; // светло-серый
    }
    return [UIColor whiteColor];
}

+ (UIColor *)primaryText {
    if ([self isModern]) {
        return [UIColor colorWithWhite:0.08 alpha:1.0];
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
    BOOL modern = [self isModern];
    UIColor *classicBlue = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];

    // Шапки: в новой теме — белая полоса (фон задаём картинкой,
    // тогда оттенок красит только кнопки) и тёмный заголовок
    UINavigationBar *nb = [UINavigationBar appearance];
    if (modern) {
        [nb setBackgroundImage:[self solidImageWithColor:[UIColor whiteColor]]
                 forBarMetrics:UIBarMetricsDefault];
        nb.tintColor = [self accentColor];
        [nb setTitleTextAttributes:[NSDictionary dictionaryWithObject:
                                    [UIColor colorWithWhite:0.08 alpha:1.0]
                                    forKey:NSForegroundColorAttributeName]];
    } else {
        // Возвращаем системный вид iOS 6
        [nb setBackgroundImage:nil forBarMetrics:UIBarMetricsDefault];
        nb.tintColor = classicBlue;
        [nb setTitleTextAttributes:[NSDictionary dictionaryWithObject:
                                    [UIColor whiteColor]
                                    forKey:NSForegroundColorAttributeName]];
    }

    // Нижняя панель: в новой теме — белая с синим выделением
    UITabBar *tb = [UITabBar appearance];
    if (modern) {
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
