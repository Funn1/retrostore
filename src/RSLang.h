#import <Foundation/Foundation.h>

extern NSString *RSLanguageChangedNotification;

// Текущий язык: "ru" (по умолчанию) или "en"
NSString *RSLangCurrent(void);
void RSLangSet(NSString *lang);

// Возвращает русский или английский вариант строки
NSString *RSSTR(NSString *ru, NSString *en);
