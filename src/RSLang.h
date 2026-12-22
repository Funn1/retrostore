#import <Foundation/Foundation.h>

extern NSString *RSLanguageChangedNotification;

// Текущий язык: "ru" (по умолчанию) или "en"
NSString *RSLangCurrent(void);
void RSLangSet(NSString *lang);

// Возвращает русский или английский вариант строки
NSString *RSSTR(NSString *ru, NSString *en);

// Экранное имя категории: русский ключ из JSON -> перевод на экране
NSString *RSDisplayCategory(NSString *cat);

// Размер с русской единицей («110.9 МБ») -> единица по текущему языку
NSString *RSDisplaySize(NSString *size);

