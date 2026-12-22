#import "RSTheme.h"

// Имена тем. Хранятся строкой, чтобы новые темы добавлялись без смены схемы.
static NSString * const RSThemeKey = @"rs_theme_name";
static NSString * const RSFlatKey  = @"rs_theme_flat"; // старый ключ, только для миграции

static NSString * const RSThemeClassic  = @"classic";
static NSString * const RSThemeFlatBlue = @"flat_blue";
static NSString * const RSThemeFlatMint = @"flat_mint";
static NSString * const RSThemeFlatRed  = @"flat_red";

@implementation RSTheme

// Валидирует имя темы и мигрирует старый выбор (rs_theme_flat),
// чтобы после обновления сохранилась та же тема, что была у пользователя
+ (NSString *)themeName {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    NSString *t = [d stringForKey:RSThemeKey];

    if (!t) {
        t = [d boolForKey:RSFlatKey] ? RSThemeFlatBlue : RSThemeClassic;
    }

    if (![t isEqualToString:RSThemeClassic]  &&
        ![t isEqualToString:RSThemeFlatBlue] &&
        ![t isEqualToString:RSThemeFlatMint] &&
        ![t isEqualToString:RSThemeFlatRed]) {
        t = RSThemeClassic;
    }
    return t;
}

+ (void)setThemeName:(NSString *)name {
    if (![name isEqualToString:RSThemeClassic]  &&
        ![name isEqualToString:RSThemeFlatBlue] &&
        ![name isEqualToString:RSThemeFlatMint] &&
        ![name isEqualToString:RSThemeFlatRed]) {
        return;
    }
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setObject:name forKey:RSThemeKey];
    // Старый ключ синхронизируем: если где-то останется код со setModern,
    // он увидит корректное состояние
    [d setBool:![name isEqualToString:RSThemeClassic] forKey:RSFlatKey];
    [d synchronize];
}

// Совместимость: "не классика" = Flat. Классика — как настоящий iOS 6.
+ (BOOL)isModern {
    return ![[self themeName] isEqualToString:RSThemeClassic];
}

+ (void)setModern:(BOOL)modern {
    [self setThemeName:modern ? RSThemeFlatBlue : RSThemeClassic];
}

// Акцент зависит от темы. Классика использует свой стальной синий
// (его красит applyAppearance), для классики возвращаем общий цвет.
+ (UIColor *)accentColor {
    NSString *t = [self themeName];
    if ([t isEqualToString:RSThemeFlatMint]) return [UIColor colorWithRed:0.10 green:0.66 blue:0.55 alpha:1.0];
    if ([t isEqualToString:RSThemeFlatRed])  return [UIColor colorWithRed:0.86 green:0.22 blue:0.19 alpha:1.0];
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

// Фон ячеек таблиц. Пока все темы светлые — белый; когда появится
// тёмная тема, метод станет возвращать цвет по теме, и все экраны
// с таблицами подхватят его без правок
+ (UIColor *)cellBackground {
    return [UIColor whiteColor];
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
        [[UINavigationBar appearance] setBackgroundImage:[self solidImageWithColor:tint]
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
    // этого селектора нет, прямой вызов ронял приложение. Проверяем селектор.
    if ([[UINavigationBar appearance] respondsToSelector:@selector(setTintColor:)]) {
        [[UINavigationBar appearance] setTintColor:tint];
    }
    if ([[UITabBar appearance] respondsToSelector:@selector(setTintColor:)]) {
        [[UITabBar appearance] setTintColor:tint];
    }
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

// Иконка вкладки «Установленные»: галочка в скруглённой рамке.
// Рисуется в стиле соседних иконок: белая линия на прозрачном фоне,
// 30x30 — цвет при выборе вкладки красит selectedImageTintColor.
+ (UIImage *)iconInstalled {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(c, [UIColor whiteColor].CGColor);
    CGContextSetLineJoin(c, kCGLineJoinRound);
    CGContextSetLineCap(c, kCGLineCapRound);

    // Рамка
    CGContextSetLineWidth(c, 2.2);
    CGContextMoveToPoint(c, 5, 10);
    CGContextAddLineToPoint(c, 5, 6);
    CGContextAddLineToPoint(c, 9, 6);
    CGContextStrokePath(c);
    CGContextMoveToPoint(c, 21, 6);
    CGContextAddLineToPoint(c, 25, 6);
    CGContextAddLineToPoint(c, 25, 10);
    CGContextStrokePath(c);
    CGContextMoveToPoint(c, 25, 20);
    CGContextAddLineToPoint(c, 25, 24);
    CGContextAddLineToPoint(c, 21, 24);
    CGContextStrokePath(c);
    CGContextMoveToPoint(c, 9, 24);
    CGContextAddLineToPoint(c, 5, 24);
    CGContextAddLineToPoint(c, 5, 20);
    CGContextStrokePath(c);

    // Галочка
    CGContextSetLineWidth(c, 3.0);
    CGContextMoveToPoint(c, 9.5, 15.5);
    CGContextAddLineToPoint(c, 13.5, 19.5);
    CGContextAddLineToPoint(c, 21.0, 10.5);
    CGContextStrokePath(c);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
