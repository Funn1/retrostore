#import "RSLang.h"

NSString *RSLanguageChangedNotification = @"RSLanguageChangedNotification";

static NSString *_lang = nil;

NSString *RSLangCurrent(void) {
    if (!_lang) {
        _lang = [[NSUserDefaults standardUserDefaults] stringForKey:@"rs_lang"];
        if (!_lang || _lang.length == 0) _lang = @"ru";
        [_lang retain];
    }
    return _lang;
}

void RSLangSet(NSString *lang) {
    if (!lang || lang.length == 0) return;
    [_lang release];
    _lang = [lang copy];
    [[NSUserDefaults standardUserDefaults] setObject:_lang forKey:@"rs_lang"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

NSString *RSSTR(NSString *ru, NSString *en) {
    return [RSLangCurrent() isEqualToString:@"en"] ? en : ru;
}

NSString *RSDisplayCategory(NSString *cat) {
    if (!cat) return cat;
    if ([cat isEqualToString:@"Игры"])         return RSSTR(@"Игры", @"Games");
    if ([cat isEqualToString:@"Приложения"])   return RSSTR(@"Приложения", @"Apps");
    if ([cat isEqualToString:@"Другое"])       return RSSTR(@"Другое", @"Other");
    if ([cat isEqualToString:@"Аркады"])       return RSSTR(@"Аркады", @"Arcade");
    if ([cat isEqualToString:@"Гонки"])        return RSSTR(@"Гонки", @"Racing");
    if ([cat isEqualToString:@"Головоломки"])  return RSSTR(@"Головоломки", @"Puzzles");
    if ([cat isEqualToString:@"РПГ"])          return RSSTR(@"РПГ", @"RPG");
    if ([cat isEqualToString:@"Экшен"])        return RSSTR(@"Экшен", @"Action");
    if ([cat isEqualToString:@"Стратегии"])    return RSSTR(@"Стратегии", @"Strategy");
    if ([cat isEqualToString:@"Симуляторы"])   return RSSTR(@"Симуляторы", @"Simulators");
    if ([cat isEqualToString:@"Интернет"])     return RSSTR(@"Интернет", @"Internet");
    if ([cat isEqualToString:@"Общение"])      return RSSTR(@"Общение", @"Social");
    if ([cat isEqualToString:@"Видео"])        return RSSTR(@"Видео", @"Video");
    if ([cat isEqualToString:@"Музыка"])       return RSSTR(@"Музыка", @"Music");
    if ([cat isEqualToString:@"Фото"])         return RSSTR(@"Фото", @"Photo");
    if ([cat isEqualToString:@"Финансы"])      return RSSTR(@"Финансы", @"Finance");
    if ([cat isEqualToString:@"Обои"])         return RSSTR(@"Обои", @"Wallpapers");
    if ([cat isEqualToString:@"Утилиты"])      return RSSTR(@"Утилиты", @"Utilities");
    if ([cat isEqualToString:@"Твики"])        return RSSTR(@"Твики", @"Tweaks");
    if ([cat isEqualToString:@"Браузеры"])     return RSSTR(@"Браузеры", @"Browsers");
    if ([cat isEqualToString:@"Офисные"])      return RSSTR(@"Офисные", @"Office");
    if ([cat isEqualToString:@"Настольные"])   return RSSTR(@"Настольные", @"Board games");

    return cat; // неизвестная категория — показываем как есть
}

NSString *RSDisplaySize(NSString *size) {
    if (!size) return size;
    NSString *out = [size stringByReplacingOccurrencesOfString:@" МБ"
                                                    withString:[NSString stringWithFormat:@" %@", RSSTR(@"МБ", @"MB")]];
    out = [out stringByReplacingOccurrencesOfString:@" КБ"
                                         withString:[NSString stringWithFormat:@" %@", RSSTR(@"КБ", @"KB")]];
    out = [out stringByReplacingOccurrencesOfString:@" ГБ"
                                         withString:[NSString stringWithFormat:@" %@", RSSTR(@"ГБ", @"GB")]];
    return out;
}
