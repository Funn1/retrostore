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
