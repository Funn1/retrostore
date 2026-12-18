#import <Foundation/Foundation.h>
#include <unistd.h>
#include <stdio.h>

#define LOG_PATH "/var/mobile/Media/Downloads/RetroStore/install.log"

static void logLine(NSString *s) {
    FILE *f = fopen(LOG_PATH, "a");
    if (f) {
        fprintf(f, "%s\n", [s UTF8String]);
        fclose(f);
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;

        NSString *path = [NSString stringWithUTF8String:argv[1]];

        // Разрешаем установку только файлов из папки загрузок RetroStore
        if (![path hasPrefix:@"/var/mobile/Media/Downloads/RetroStore/"]) {
            logLine([NSString stringWithFormat:@"helper: путь вне разрешённой папки: %@", path]);
            return 3;
        }

        NSString *ext = [[path pathExtension] lowercaseString];
        NSString *cmd = nil;

        if ([ext isEqualToString:@"deb"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/dpkg"]) {
                logLine(@"helper: dpkg не найден (/usr/bin/dpkg)");
                return 5;
            }
            cmd = [NSString stringWithFormat:@"/usr/bin/dpkg -i '%@'", path];
        } else if ([ext isEqualToString:@"ipa"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/ipainstaller"]) {
                logLine(@"helper: ipainstaller не установлен. Установите из Cydia: ipainstaller и AppSync.");
                return 6;
            }
            cmd = [NSString stringWithFormat:@"/usr/bin/ipainstaller '%@'", path];
        } else {
            logLine([NSString stringWithFormat:@"helper: неизвестный формат %@", ext]);
            return 4;
        }

        // Поднимаем реальные UID/GID до root
        setuid(0);
        setgid(0);

        // Запускаем установку и собираем весь вывод: ipainstaller всегда
        // выходит с кодом 0, а результат печатает True/False — проверяем текст
        NSString *full = [NSString stringWithFormat:@"%@ 2>&1", cmd];
        FILE *p = popen([full UTF8String], "r");
        NSMutableString *out = [NSMutableString string];
        if (p) {
            char buf[512];
            while (fgets(buf, sizeof(buf), p)) [out appendFormat:@"%s", buf];
        }
        int rc = p ? pclose(p) : -1;
        if (out.length > 0) logLine(out);

        if ([ext isEqualToString:@"deb"]) {
            // dpkg возвращает честный код
            return (rc == 0) ? 0 : 8;
        }

        // ipa: успех = в выводе есть «successfully» (или напечатано True)
        BOOL ok = ([out rangeOfString:@"successfully"].location != NSNotFound) ||
                  ([out rangeOfString:@"True"].location != NSNotFound);

        if (ok && rc == 0) {
            // Обновляем кэш иконок, чтобы новое приложение увидел спрингборд
            system("/usr/bin/uicache -a >/dev/null 2>&1 || uicache >/dev/null 2>&1");
            return 0;
        }

        logLine(@"helper: ipainstaller не подтвердил установку");
        return 7;
    }
}
