#import <Foundation/Foundation.h>
#include <unistd.h>
#include <stdio.h>

#define LOG_PATH "/var/mobile/Media/Downloads/RetroStore/install.log"
#define DL_DIR   "/var/mobile/Media/Downloads/RetroStore/"

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;

        NSString *path = [NSString stringWithUTF8String:argv[1]];

        // Разрешаем установку только файлов из папки загрузок RetroStore
        if (![path hasPrefix:@DL_DIR]) return 3;

        NSString *ext = [[path pathExtension] lowercaseString];
        NSString *cmd = nil;

        if ([ext isEqualToString:@"deb"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/dpkg"]) return 5;
            cmd = [NSString stringWithFormat:@"/usr/bin/dpkg -i '%@'", path];
        } else if ([ext isEqualToString:@"ipa"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/ipainstaller"]) return 6;
            cmd = [NSString stringWithFormat:@"/usr/bin/ipainstaller '%@'", path];
        } else {
            return 4;
        }

        setuid(0);
        setgid(0);

        // Начинаем лог с чистого листа
        FILE *f = fopen(LOG_PATH, "w");
        if (f) {
            fprintf(f, "helper: %s\n", [cmd UTF8String]);
            fclose(f);
        }

        // Вывод команды целиком — в лог (редирект делает sh от root)
        NSString *full = [NSString stringWithFormat:@"%@ >> '%@' 2>&1", cmd, @LOG_PATH];
        int rc = system([full UTF8String]);

        // Читаем, что реально напечатала команда
        NSString *log = [NSString stringWithContentsOfFile:@LOG_PATH
                                                  encoding:NSUTF8StringEncoding
                                                     error:nil];

        BOOL ok = (rc == 0);
        if ([ext isEqualToString:@"ipa"]) {
            // ipainstaller всегда выходит с кодом 0 — успех определяем по печати
            ok = ok && log && [log rangeOfString:@"successfully"].location != NSNotFound;
        }

        if (ok) {
            // Обновляем кэш иконок, чтобы спрингборд увидел новое приложение
            system("/usr/bin/uicache -a >/dev/null 2>&1");
            return 0;
        }
        return 7;
    }
}
