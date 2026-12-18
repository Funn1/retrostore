#import <UIKit/UIKit.h>

@interface RSHomeVC : UIViewController
// Баннер можно задать вручную; если не задан — возьмём первое приложение из каталога
@property (nonatomic, retain) NSDictionary *featuredApp;
@end
