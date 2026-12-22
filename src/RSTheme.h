#import <UIKit/UIKit.h>

#define RSThemeChangedNotification @"RSThemeChanged"

@interface RSTheme : NSObject

// Текущая тема: NO = классика iOS 6 (по умолчанию), YES = Flat
+ (BOOL)isModern;
+ (void)setModern:(BOOL)modern;

+ (UIColor *)accentColor;
+ (UIColor *)pageBackground;
+ (UIColor *)primaryText;
+ (UIColor *)secondaryText;
+ (UIColor *)cellBackground;
+ (UIImage *)solidImageWithColor:(UIColor *)color;
+ (void)applyAppearance;

+ (UIImage *)iconHome;
+ (UIImage *)iconGrid;
+ (UIImage *)iconGear;
+ (UIImage *)iconInstalled;
+ (NSString *)themeName;
+ (void)setThemeName:(NSString *)name;

@end
