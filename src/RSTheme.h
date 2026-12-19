#import <UIKit/UIKit.h>

// Две темы RetroStore
#define RSThemeKindClassic 0   // iOS 6, как было
#define RSThemeKindFlat    1   // Flat: плоские цвета, чистые линии

NSString * const RSThemeChangedNotification;

@interface RSTheme : NSObject

+ (NSInteger)current;
+ (void)setCurrent:(NSInteger)t;
+ (BOOL)isModern; // «не-классическая» тема; сейчас это Flat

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
