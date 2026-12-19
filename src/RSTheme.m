#import "RSTheme.h"

NSString * const RSThemeChangedNotification = @"RSThemeChanged";

// Ключ со сбросом: старое сохранённое значение забывается,
// при первом запуске новой сборки включается iOS 6
static NSString * const RSThemeKey = @"RSThemeKind.v2";

@implementation RSTheme

#pragma mark - Выбор темы

+ (NSInteger)current {
    NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:RSThemeKey];
    // Любое неизвестное значение — откат на iOS 6, она по умолчанию
    if (v < 0 || v >= RSThemeKindCount) v = RSThemeKindClassic;
    return v;
}

+ (void)setCurrent:(NSInteger)t {
    if (t < 0 || t >= RSThemeKindCount) t = RSThemeKindClassic;
    [[NSUserDefaults standardUserDefaults] setInteger:t forKey:RSThemeKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (BOOL)isModern {
    return [self current] != RSThemeKindClassic;
}

#pragma mark - Список тем

+ (NSInteger)themeCount {
    return RSThemeKindCount;
}

+ (NSString *)themeNameAtIndex:(NSInteger)i {
    switch (i) {
        case RSThemeKindClassic:  return @"iOS 6 (классика)";
        case RSThemeKindFlat:     return @"Flat";
        case RSThemeKindMint:     return @"Мятная";
        case RSThemeKindLavender: return @"Лавандовая";
        case RSThemeKindGarnet:   return @"Гранатовая";
        default:                  return @"iOS 6 (классика)";
    }
}

+ (UIColor *)accentColorAtIndex:(NSInteger)i {
    switch (i) {
        case RSThemeKindFlat:     return [UIColor colorWithRed:0.05 green:0.50 blue:0.93 alpha:1.0];
        case RSThemeKindMint:     return [UIColor colorWithRed:0.00 green:0.62 blue:0.50 alpha:1.0];
        case RSThemeKindLavender: return [UIColor colorWithRed:0.48 green:0.36 blue:0.85 alpha:1.0];
        case RSThemeKindGarnet:   return [UIColor colorWithRed:0.78 green:0.20 blue:0.30 alpha:1.0];
        default:                  return [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    }
}

#pragma mark - Цвета активной темы

+ (UIColor *)accentColor {
    return [self accentColorAtIndex:[self current]];
}

+ (UIColor *)pageBackground {
    if ([self isModern]) {
        return [UIColor colorWithRed:0.95 green:0.96 blue:0.98 alpha:1.0];
    }
    return [UIColor whiteColor];
}

+ (UIColor *)primaryText {
    if ([self isModern]) {
        return [UIColor colorWithWhite:0.10 alpha:1.0];
    }
    return [UIColor colorWithWhite:0.3 alpha:1.0];
}

+ (UIColor *)secondaryText {
    if ([self isModern]) {
        return [UIColor colorWithWhite:0.45 alpha:1.0];
    }
    return [UIColor colorWithWhite:0.35 alpha:1.0];
}

+ (UIColor *)slideTextPrimary {
    if ([self isModern]) {
        return [UIColor colorWithWhite:0.10 alpha:1.0];
    }
    return [UIColor whiteColor];
}

+ (UIColor *)slideTextSecondary {
    if ([self isModern]) {
        return [UIColor colorWithWhite:0.45 alpha:1.0];
    }
    return [UIColor colorWithWhite:0.9 alpha:1.0];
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

#pragma mark - Иконки вкладок: классика — плотная заливка iOS 6, темы — тонкий контур

+ (UIImage *)iconHome {
    BOOL outline = [self isModern];
    UIColor *c = outline ? [self accentColor] : [UIColor whiteColor];

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef g = UIGraphicsGetCurrentContext();

    // Крыша
    CGContextMoveToPoint(g, 2.5, 14.0);
    CGContextAddLineToPoint(g, 15.0, 3.0);
    CGContextAddLineToPoint(g, 27.5, 14.0);
    CGContextClosePath(g);

    // Корпус со скруглёнными углами
    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6.0, 12.0, 18.0, 15.0)
                                                    cornerRadius:2.5];

    if (outline) {
        CGContextSetStrokeColorWithColor(g, c.CGColor);
        CGContextSetLineWidth(g, 2.3);
        CGContextSetLineJoin(g, kCGLineJoinRound);
        CGContextSetLineCap(g, kCGLineCapRound);
        CGContextStrokePath(g);

        body.lineWidth = 2.3;
        body.lineCapStyle = kCGLineCapRound;
        [body stroke];

        // Дверь
        UIBezierPath *door = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(12.0, 18.0, 6.0, 9.0)
                                                        cornerRadius:3.0];
        door.lineWidth = 2.3;
        [door stroke];
    } else {
        CGContextSetFillColorWithColor(g, c.CGColor);
        CGContextFillPath(g);
        [body fill];

        // Дверь вырезаем — классический силуэт домика
        CGContextSetBlendMode(g, kCGBlendModeClear);
        UIBezierPath *door = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(12.0, 18.0, 6.0, 9.0)
                                                        cornerRadius:3.0];
        [door fill];
        CGContextSetBlendMode(g, kCGBlendModeNormal);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)iconGrid {
    BOOL outline = [self isModern];
    UIColor *c = outline ? [self accentColor] : [UIColor whiteColor];

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef g = UIGraphicsGetCurrentContext();

    if (outline) {
        // Четыре скруглённые рамки
        CGContextSetStrokeColorWithColor(g, c.CGColor);
        CGContextSetLineWidth(g, 2.3);
        CGContextSetLineJoin(g, kCGLineJoinRound);
        CGContextStrokeRect(g, CGRectMake(4.5, 4.5, 9.5, 9.5));
        CGContextStrokeRect(g, CGRectMake(16.0, 4.5, 9.5, 9.5));
        CGContextStrokeRect(g, CGRectMake(4.5, 16.0, 9.5, 9.5));
        CGContextStrokeRect(g, CGRectMake(16.0, 16.0, 9.5, 9.5));
    } else {
        // Четыре скруглённых квадратика
        [c setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4.5, 4.5, 9.5, 9.5) cornerRadius:3.0] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(16.0, 4.5, 9.5, 9.5) cornerRadius:3.0] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4.5, 16.0, 9.5, 9.5) cornerRadius:3.0] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(16.0, 16.0, 9.5, 9.5) cornerRadius:3.0] fill];
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)iconGear {
    BOOL outline = [self isModern];
    UIColor *c = outline ? [self accentColor] : [UIColor whiteColor];

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef g = UIGraphicsGetCurrentContext();

    if (outline) {
        // Кольцо, точка в центре и короткие зубья
        CGContextSetStrokeColorWithColor(g, c.CGColor);
        CGContextSetLineWidth(g, 2.3);
        CGContextAddEllipseInRect(g, CGRectMake(8.5, 8.5, 13.0, 13.0));
        CGContextStrokePath(g);

        CGContextSetFillColorWithColor(g, c.CGColor);
        int i;
        for (i = 0; i < 12; i++) {
            float a = i * M_PI / 6.0f;
            float x = 15.0f + 11.5f * cosf(a);
            float y = 15.0f + 11.5f * sinf(a);
            CGContextFillRect(g, CGRectMake(x - 1.75f, y - 1.75f, 3.5f, 3.5f));
        }
        CGContextFillEllipseInRect(g, CGRectMake(12.75, 12.75, 4.5, 4.5));
    } else {
        // Плотная шестерёнка: диск, 12 зубьев, вырезанный центр
        CGContextSetFillColorWithColor(g, c.CGColor);
        CGContextFillEllipseInRect(g, CGRectMake(5.5, 5.5, 19.0, 19.0));

        int i;
        for (i = 0; i < 12; i++) {
            float a = i * M_PI / 6.0f;
            float x = 15.0f + 12.5f * cosf(a);
            float y = 15.0f + 12.5f * sinf(a);
            CGContextFillRect(g, CGRectMake(x - 2.25f, y - 2.25f, 4.5f, 4.5f));
        }

        CGContextSetBlendMode(g, kCGBlendModeClear);
        CGContextFillEllipseInRect(g, CGRectMake(11.0, 11.0, 8.0, 8.0));
        CGContextSetBlendMode(g, kCGBlendModeNormal);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)iconSearch {
    BOOL outline = [self isModern];
    UIColor *c = outline ? [self accentColor] : [UIColor whiteColor];

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(24, 24), NO, 0);
    CGContextRef g = UIGraphicsGetCurrentContext();

    if (outline) {
        CGContextSetStrokeColorWithColor(g, c.CGColor);
        CGContextSetLineWidth(g, 2.4);
        CGContextSetLineCap(g, kCGLineCapRound);
        CGContextAddEllipseInRect(g, CGRectMake(3.5, 3.5, 11.0, 11.0));
        CGContextStrokePath(g);
        CGContextMoveToPoint(g, 14.0, 14.0);
        CGContextAddLineToPoint(g, 20.0, 20.0);
        CGContextStrokePath(g);
    } else {
        // Классика: тонкая лупа без жирной заливки — раньше она слипалась в кляксу
        CGContextSetStrokeColorWithColor(g, c.CGColor);
        CGContextSetLineWidth(g, 2.6);
        CGContextSetLineCap(g, kCGLineCapRound);
        CGContextAddEllipseInRect(g, CGRectMake(4.0, 4.0, 10.0, 10.0));
        CGContextStrokePath(g);
        CGContextMoveToPoint(g, 13.8, 13.8);
        CGContextAddLineToPoint(g, 19.5, 19.5);
        CGContextStrokePath(g);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)iconDots {
    BOOL outline = [self isModern];
    UIColor *c = outline ? [self accentColor] : [UIColor whiteColor];

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(24, 24), NO, 0);
    CGContextRef g = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(g, c.CGColor);
    CGContextFillEllipseInRect(g, CGRectMake(4, 10, 4, 4));
    CGContextFillEllipseInRect(g, CGRectMake(10, 10, 4, 4));
    CGContextFillEllipseInRect(g, CGRectMake(16, 10, 4, 4));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

#pragma mark - Оформление шапок и панелей

+ (void)applyAppearance {
    BOOL modern = [self isModern];
    UIColor *classicBlue = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];

    UINavigationBar *nb = [UINavigationBar appearance];
    if (modern) {
        // Современные темы: полоса в цвет акцента. iOS 6 рисует заголовок
        // белым, что бы мы ни задавали атрибутами — на цветном фоне он читается всегда
        [nb setBackgroundImage:[self solidImageWithColor:[self accentColor]]
                 forBarMetrics:UIBarMetricsDefault];
        nb.tintColor = [UIColor whiteColor];
        [nb setTitleTextAttributes:[NSDictionary dictionaryWithObject:
                                    [UIColor whiteColor]
                                    forKey:NSForegroundColorAttributeName]];
    } else {
        // iOS 6: системный вид с градиентом
        [nb setBackgroundImage:nil forBarMetrics:UIBarMetricsDefault];
        nb.tintColor = classicBlue;
        [nb setTitleTextAttributes:[NSDictionary dictionaryWithObject:
                                    [UIColor whiteColor]
                                    forKey:NSForegroundColorAttributeName]];
    }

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
