#import <Foundation/Foundation.h>
#include <unistd.h>
#include <stdio.h>

#define LOG_PATH "/var/mobile/Media/Downloads/RetroStore/install.log"
#define DL_DIR   "/var/mobile/Media/Downloads/RetroStore/"
#define PLIST_DIR  "/var/mobile/Library/RetroStore"
#define PLIST_PATH PLIST_DIR "/installed.plist"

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

// Записывает установленную версию: появляется метка «УСТАНОВЛЕНО»
static void markInstalled(NSString *key, NSString *ver) {
    if (!key || key.length == 0 || !ver || ver.length == 0) return;
    system("mkdir -p " PLIST_DIR);
    NSMutableDictionary *d = [NSMutableDictionary dictionaryWithContentsOfFile:@PLIST_PATH];
    if (!d) d = [NSMutableDictionary dictionary];
    [d setObject:ver forKey:key];
    [d writeToFile:@PLIST_PATH atomically:YES];
    alog([NSString stringWithFormat:@"helper: в installed.plist записано %@ = %@", key, ver]);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        setuid(0);
        setgid(0);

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
            // Вывод пишем в лог: по нему приложение показывает настоящую ошибку
            cmd = [NSString stringWithFormat:@"/usr/bin/dpkg -i '%@' >> '%@' 2>&1", path, @LOG_PATH];
        } else if ([ext isEqualToString:@"ipa"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/ipainstaller"]) {
                wlog(@"helper: ipainstaller НЕ НАЙДЕН. Установи пакет ipainstaller из Cydia (BigBoss) — без него ipa ставить нечем");
                return 6;
            }
            cmd = [NSString stringWithFormat:@"/usr/bin/ipainstaller '%@' >> '%@' 2>&1", path, @LOG_PATH];
        } else {
            wlog(@"helper: неизвестный формат файла");
            return 4;
        }

        int rc = system([cmd UTF8String]);

        NSString *log = [NSString stringWithContentsOfFile:@LOG_PATH
                                                  encoding:NSUTF8StringEncoding error:nil];

        // deb: dpkg возвращает честный код, доверяем ему.
        // ipa: ipainstaller возвращает ненулевой код даже при успешной установке,
        // поэтому верим его строке «successfully» в логе
        BOOL ok = (rc == 0);
        if ([ext isEqualToString:@"ipa"] &&
            log && [log rangeOfString:@"successfully" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            ok = YES;
        }

        if (ok) {
            // Обновляем кэш иконок, чтобы приложение появилось сразу.
            // uicache может отсутствовать — тогда перезапускаем SpringBoard
            BOOL refreshed = NO;

            if ([[NSFileManager defaultManager] fileExistsAtPath:@"/usr/bin/uicache"]) {
                NSString *uic = [NSString stringWithFormat:@"/usr/bin/uicache -a >> '%@' 2>&1", @LOG_PATH];
                int uirc = system([uic UTF8String]);
                alog([NSString stringWithFormat:@"helper: uicache rc=%d", uirc]);
                refreshed = (uirc == 0);
            } else {
                alog(@"helper: /usr/bin/uicache не найден");
            }

            if (!refreshed) {
                int krc = system("/usr/bin/killall SpringBoard >> '" LOG_PATH "' 2>&1");
                alog([NSString stringWithFormat:@"helper: SpringBoard перезапущен (rc=%d)", krc]);
            }

            // argv[2] — идентификатор, argv[3] — версия
            if (argc >= 4) {
                markInstalled([NSString stringWithUTF8String:argv[2]],
                              [NSString stringWithUTF8String:argv[3]]);
            }
            alog(@"helper: установка завершена успешно");
            return 0;
        }
        alog(@"helper: установка не удалась, смотри вывод выше");
        return 7;
    }
}
