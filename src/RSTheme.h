#import <UIKit/UIKit.h>

// Темы RetroStore
#define RSThemeKindClassic  0   // iOS 6 — по умолчанию
#define RSThemeKindFlat     1   // Flat: голубой акцент, светлые тона
#define RSThemeKindMint     2   // Мятная: зелёный акцент
#define RSThemeKindLavender 3   // Лавандовая: сиреневый акцент
#define RSThemeKindGarnet   4   // Гранатовая: тёмно-красный акцент

#define RSThemeKindCount    5

NSString * const RSThemeChangedNotification;

@interface RSTheme : NSObject

+ (NSInteger)current;
+ (void)setCurrent:(NSInteger)t;
// «Не-классическая» тема: светлый современный стиль вместо градиентов iOS 6
+ (BOOL)isModern;

// Список тем для настроек
+ (NSInteger)themeCount;
+ (NSString *)themeNameAtIndex:(NSInteger)i;
+ (UIColor *)accentColorAtIndex:(NSInteger)i;

// Цвета активной темы
+ (UIColor *)accentColor;
+ (UIColor *)pageBackground;
+ (UIColor *)primaryText;
+ (UIColor *)secondaryText;

// Цвета текста на слайде: в классике белые на синем,
// в современных темах тёмные на белой карточке
+ (UIColor *)slideTextPrimary;
+ (UIColor *)slideTextSecondary;

+ (UIImage *)solidImageWithColor:(UIColor *)color;

// Иконки: стиль и цвет выбирает активная тема сама
+ (UIImage *)iconHome;
+ (UIImage *)iconGrid;
+ (UIImage *)iconGear;
+ (UIImage *)iconSearch;
+ (UIImage *)iconDots;

+ (void)applyAppearance;

@end
