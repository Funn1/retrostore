#import <Foundation/Foundation.h>
#include <unistd.h>
#include <stdio.h>

#define LOG_PATH "/var/mobile/Media/Downloads/RetroStore/install.log"
#define DL_DIR   "/var/mobile/Media/Downloads/RetroStore/"

static void wlog(NSString *line) {
    FILE *f = fopen(LOG_PATH, "w");
    if (f) {
        fprintf(f, "%s\n", [line UTF8String]);
        fclose(f);
    }
}

static void alog(NSString *line) {
    FILE *f = fopen(LOG_PATH, "a");
    if (f) {
        fprintf(f, "%s\n", [line UTF8String]);
        fclose(f);
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
        setuid(0);
        setgid(0);

        // Лог пишем всегда и сразу — даже если дальше что-то не так
        if (argc < 2) { wlog(@"helper: нет аргумента (не передан файл)"); return 2; }

        NSString *path = [NSString stringWithUTF8String:argv[1]];
        if (![path hasPrefix:@DL_DIR]) {
            wlog(@"helper: файл вне папки загрузок RetroStore");
            return 3;
        }

        NSString *ext = [[path pathExtension] lowercaseString];
        NSString *cmd = nil;

        if ([ext isEqualToString:@"deb"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/dpkg"]) {
                wlog(@"helper: /usr/bin/dpkg не найден");
                return 5;
            }
            cmd = [NSString stringWithFormat:@"/usr/bin/dpkg -i '%@'", path];
        } else if ([ext isEqualToString:@"ipa"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/ipainstaller"]) {
                wlog(@"helper: ipainstaller НЕ НАЙДЕН. Установи пакет ipainstaller из Cydia (BigBoss) — без него ipa ставить нечем");
                return 6;
            }
            cmd = [NSString stringWithFormat:@"/usr/bin/ipainstaller '%@'", path];
        } else {
            wlog(@"helper: неизвестный формат файла");
            return 4;
        }

        NSString *full = [NSString stringWithFormat:@"%@ >> '%@' 2>&1", cmd, @LOG_PATH];
        int rc = system([full UTF8String]);

        NSString *log = [NSString stringWithContentsOfFile:@LOG_PATH
                                                  encoding:NSUTF8StringEncoding error:nil];
        BOOL ok = (rc == 0);
        if ([ext isEqualToString:@"ipa"]) {
            ok = ok && log && [log rangeOfString:@"successfully"].location != NSNotFound;
        }

        if (ok) {
            system("/usr/bin/uicache -a >/dev/null 2>&1");
            alog(@"helper: установка завершена успешно");
            return 0;
        }
        alog(@"helper: установка не удалась, смотри вывод выше");
        return 7;
    }
}
