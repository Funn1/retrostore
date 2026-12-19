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
    return [UIColor colorWithRed:0.13 green:0.42 blue:0.83 alpha:1.0];   // классический синий
}

+ (UIColor *)navTintColor {
    if ([self isModern]) {
        return [UIColor whiteColor]; // плоская белая шапка
    }
    return [UIColor colorWithRed:0.13 green:0.42 blue:0.83 alpha:1.0];
}

+ (UIColor *)pageBackground {
    if ([self isModern]) {
        return [UIColor colorWithRed:0.949 green:0.949 blue:0.969 alpha:1.0]; // #F2F2F7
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

+ (NSDictionary *)navTitleAttributes {
    if ([self isModern]) {
        return [NSDictionary dictionaryWithObject:[UIColor colorWithWhite:0.08 alpha:1.0]
                                           forKey:NSForegroundColorAttributeName];
    }
    return [NSDictionary dictionaryWithObject:[UIColor whiteColor]
                                       forKey:NSForegroundColorAttributeName];
}

+ (void)applyAppearance {
    UINavigationBar *nb = [UINavigationBar appearance];
    nb.tintColor = [self navTintColor];
    [nb setTitleTextAttributes:[self navTitleAttributes]];

    UITabBar *tb = [UITabBar appearance];
    tb.tintColor = [self accentColor];
}

@end
