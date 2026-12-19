#import <UIKit/UIKit.h>

// Две темы RetroStore
#define RSThemeKindClassic 0   // iOS 6, как было
#define RSThemeKindModern  1   // iOS 27, новая светлая плоская

NSString * const RSThemeChangedNotification;

@interface RSTheme : NSObject

+ (NSInteger)current;
+ (void)setCurrent:(NSInteger)t;
+ (BOOL)isModern;

// Цвета активной темы
+ (UIColor *)accentColor;       // акцент: кнопки, выделение
+ (UIColor *)navTintColor;      // цвет навбара
+ (UIColor *)pageBackground;    // фон списков и страниц
+ (UIColor *)primaryText;
+ (UIColor *)secondaryText;
+ (NSDictionary *)navTitleAttributes;

// Прописывает цвета навбару и таббару через UIAppearance
+ (void)applyAppearance;

@end
