#import <UIKit/UIKit.h>

// Две темы RetroStore
#define RSThemeKindClassic 0   // iOS 6, как было
#define RSThemeKindModern  1   // iOS 27, светлая плоская

NSString * const RSThemeChangedNotification;

@interface RSTheme : NSObject

+ (NSInteger)current;
+ (void)setCurrent:(NSInteger)t;
+ (BOOL)isModern;

// Цвета активной темы
+ (UIColor *)accentColor;       // акцент: кнопки, выделение
+ (UIColor *)pageBackground;    // фон списков и страниц
+ (UIColor *)primaryText;
+ (UIColor *)secondaryText;

// Утилита: однопиксельная картинка цвета (для фона шапок)
+ (UIImage *)solidImageWithColor:(UIColor *)color;

// Прописывает шапкам и таббару вид активной темы
+ (void)applyAppearance;

@end
