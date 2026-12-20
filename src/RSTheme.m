#import "RSTheme.h"

static NSString * const RSFlatKey = @"rs_theme_flat";

@implementation RSTheme

// Нет сохранённого выбора — работаем как настоящий iOS 6.
// Flat включается ТОЛЬКО явным выбором пользователя в настройках.
+ (BOOL)isModern {
    return [[NSUserDefaults standardUserDefaults] boolForKey:RSFlatKey];
}

+ (void)setModern:(BOOL)modern {
    [[NSUserDefaults standardUserDefaults] setBool:modern forKey:RSFlatKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (UIColor *)accentColor {
    return [UIColor colorWithRed:0.20 green:0.48 blue:0.86 alpha:1.0];
}

+ (UIColor *)pageBackground {
    // ВАЖНО: не groupTableViewBackgroundColor! На plain-таблицах iOS 6
    // этот цвет рендерится ЧЁРНЫМ. Явный светло-серый — безопасен и близок
    // к каноничному фону списков iOS 6.
    return [self isModern]
        ? [UIColor colorWithRed:0.95 green:0.96 blue:0.98 alpha:1.0]
        : [UIColor colorWithRed:0.94 green:0.94 blue:0.96 alpha:1.0];
}

+ (UIColor *)primaryText {
    return [UIColor colorWithWhite:0.15 alpha:1.0];
}

+ (UIColor *)secondaryText {
    return [UIColor colorWithRed:0.45 green:0.47 blue:0.50 alpha:1.0];
}

+ (UIImage *)solidImageWithColor:(UIColor *)color {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(1.0, 1.0), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, color.CGColor);
    CGContextFillRect(c, CGRectMake(0, 0, 1, 1));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (void)applyAppearance {
    BOOL modern = [self isModern];
    UIColor *tint = modern ? [self accentColor]
                           : [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];

    if (modern) {
        [[UINavigationBar appearance] setBackgroundImage:[self solidImageWithColor:[self accentColor]]
                                          forBarMetrics:UIBarMetricsDefault];
        [[UITabBar appearance] setBackgroundImage:[self solidImageWithColor:[UIColor whiteColor]]];
    } else {
        // Классика: снимаем всё, что Flat мог наложить ранее.
        // Системный вид iOS 6 восстанавливается сам.
        [[UINavigationBar appearance] setBackgroundImage:nil forBarMetrics:UIBarMetricsDefault];
        [[UITabBar appearance] setBackgroundImage:nil];
    }

    // На iOS 6 заголовки панелей читают только ключи UITextAttribute*,
    // NSForegroundColorAttributeName они молча игнорируют — оттого «сливался» текст
    [[UINavigationBar appearance] setTitleTextAttributes:
        [NSDictionary dictionaryWithObject:[UIColor whiteColor]
                                    forKey:UITextAttributeTextColor]];

    // tintColor не является UI_APPEARANCE_SELECTOR: у appearance-прокси
    // этого селектора нет, и прямой вызов ронял приложение
    // (unrecognized selector) при каждом переключении темы.
    // Проверяем селектор: на iOS 6 пропускаем, где валиден — красим.
    if ([[UINavigationBar appearance] respondsToSelector:@selector(setTintColor:)]) {
        [[UINavigationBar appearance] setTintColor:tint];
    }
    if ([[UITabBar appearance] respondsToSelector:@selector(setTintColor:)]) {
        [[UITabBar appearance] setTintColor:tint];
    }

    // Шрифты здесь не трогаем — глобальные подмены шрифта
    // и были источником «слипания» текста
}

+ (UIImage *)iconHome {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(c, [UIColor whiteColor].CGColor);
    CGContextSetLineWidth(c, 2.2);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextMoveToPoint(c, 4, 15);
    CGContextAddLineToPoint(c, 15, 5);
    CGContextAddLineToPoint(c, 26, 15);
    CGContextStrokePath(c);
    CGContextMoveToPoint(c, 7, 13);
    CGContextAddLineToPoint(c, 7, 26);
    CGContextAddLineToPoint(c, 23, 26);
    CGContextAddLineToPoint(c, 23, 13);
    CGContextStrokePath(c);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)iconGrid {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, [UIColor whiteColor].CGColor);
    CGContextFillRect(c, CGRectMake(4, 4, 9, 9));
    CGContextFillRect(c, CGRectMake(17, 4, 9, 9));
    CGContextFillRect(c, CGRectMake(4, 17, 9, 9));
    CGContextFillRect(c, CGRectMake(17, 17, 9, 9));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)iconGear {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(c, [UIColor whiteColor].CGColor);
    CGContextSetLineWidth(c, 2.2);
    CGContextAddEllipseInRect(c, CGRectMake(9, 9, 12, 12));
    CGContextStrokePath(c);
    for (int i = 0; i < 8; i++) {
        float a = i * M_PI / 4.0;
        CGContextMoveToPoint(c, 15 + cosf(a) * 7, 15 + sinf(a) * 7);
        CGContextAddLineToPoint(c, 15 + cosf(a) * 11, 15 + sinf(a) * 11);
        CGContextStrokePath(c);
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
