#import "RSAppDetailVC.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - Полноэкранный просмотр скриншота

@interface RSShotViewerVC : UIViewController {
    UIImage *_image;
}
- (id)initWithImage:(UIImage *)image;
@end

@implementation RSShotViewerVC

- (id)initWithImage:(UIImage *)image {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _image = [image retain];
    }
    return self;
}

- (void)dealloc {
    [_image release];
    [super dealloc];
}

- (void)loadView {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    v.backgroundColor = [UIColor blackColor];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.view = v;
    [v release];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    UIImageView *iv = [[UIImageView alloc] initWithFrame:self.view.bounds];
    iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.image = _image;
    [self.view addSubview:iv];
    [iv release];

    self.navigationItem.rightBarButtonItem = [[[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(close)] autorelease];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(close)];
    [self.view addGestureRecognizer:tap];
    [tap release];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end

#pragma mark - Карточка приложения

@implementation RSAppDetailVC {
    NSDictionary *_app;
    NSArray *_shots;
    UIAlertView *_progressAlert;
}

- (id)initWithApp:(NSDictionary *)app {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _app = [app retain];
        self.title = [_app objectForKey:@"name"];
    }
    return self;
}

- (void)dealloc {
    [_app release];
    [_shots release];
    [super dealloc];
}

- (void)loadView {
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    scroll.alwaysBounceVertical = YES;
    scroll.backgroundColor = [UIColor whiteColor];
    self.view = scroll;
    [scroll release];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CGFloat w = 320;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 210)];
    [self.view addSubview:header];
    [header release];

    CAGradientLayer *grad = [CAGradientLayer layer];
    grad.frame = CGRectMake(0, 0, w, 210);
    grad.colors = [NSArray arrayWithObjects:
                   (id)[UIColor colorWithRed:0.13 green:0.42 blue:0.83 alpha:1.0].CGColor,
                   (id)[UIColor colorWithRed:0.05 green:0.22 blue:0.55 alpha:1.0].CGColor, nil];
    [self.view.layer insertSublayer:grad atIndex:0];

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(20, 32, 80, 80)];
    icon.layer.cornerRadius = 16.0;
    icon.clipsToBounds = YES;
    icon.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.25];
    NSString *iconUrl = [_app objectForKey:@"icon"];
    if (iconUrl && iconUrl.length > 5) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:iconUrl]]];
            if (img) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    icon.image = img;
                });
            }
        });
    }
    [self.view addSubview:icon];
    [icon release];

    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(114, 36, w - 134, 24)];
    name.text = [_app objectForKey:@"name"];
    name.font = [UIFont boldSystemFontOfSize:19];
    name.textColor = [UIColor whiteColor];
    name.backgroundColor = [UIColor clearColor];
    [self.view addSubview:name];
    [name release];

    UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(114, 62, w - 134, 18)];
    meta.text = [NSString stringWithFormat:@"%@ · %@", [_app objectForKey:@"version"], [_app objectForKey:@"size"]];
    meta.font = [UIFont systemFontOfSize:13];
    meta.textColor = [UIColor colorWithWhite:0.9 alpha:1.0];
    meta.backgroundColor = [UIColor clearColor];
    [self.view addSubview:meta];
    [meta release];

    UILabel *cat = [[UILabel alloc] initWithFrame:CGRectMake(114, 82, w - 134, 18)];
    cat.text = [_app objectForKey:@"category"];
    cat.font = [UIFont systemFontOfSize:13];
    cat.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    cat.backgroundColor = [UIColor clearColor];
    [self.view addSubview:cat];
    [cat release];

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    btn.frame = CGRectMake(114, 118, 160, 42);
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [btn setTitle:@"СКАЧАТЬ" forState:UIControlStateNormal];
    [btn addTarget:self action:@selector(downloadTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:btn];

    // Раскладка ниже хедера: скриншоты (если есть), описание, разработчик
    CGFloat y = 226;

    [_shots release];
    _shots = [[_app objectForKey:@"screenshots"] retain];

    if (_shots.count > 0) {
        UILabel *shotsTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 22)];
        shotsTitle.text = @"Скриншоты";
        shotsTitle.font = [UIFont boldSystemFontOfSize:16];
        shotsTitle.textColor = [UIColor colorWithWhite:0.3 alpha:1.0];
        [self.view addSubview:shotsTitle];
        [shotsTitle release];

        y += 28;

        CGFloat cellW = 150, cellH = 225, gap = 12;
        UIScrollView *shotsScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, y, w, cellH + 4)];
        shotsScroll.showsHorizontalScrollIndicator = NO;
        shotsScroll.contentSize = CGSizeMake(16 + _shots.count * (cellW + gap), cellH);
        shotsScroll.backgroundColor = [UIColor whiteColor];
        [self.view addSubview:shotsScroll];
        [shotsScroll release];

        for (int i = 0; i < (int)_shots.count; i++) {
            UIImageView *shot = [[UIImageView alloc] initWithFrame:CGRectMake(16 + i * (cellW + gap), 2, cellW, cellH)];
            shot.tag = 500 + i;
            shot.layer.cornerRadius = 8.0;
            shot.clipsToBounds = YES;
            shot.backgroundColor = [UIColor colorWithWhite:0.92 alpha:1.0];
            shot.contentMode = UIViewContentModeScaleAspectFill;
            shot.userInteractionEnabled = YES;

            UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(shotTapped:)];
            [shot addGestureRecognizer:t];
            [t release];

            [shotsScroll addSubview:shot];
            [shot release];

            [self loadImage:[_shots objectAtIndex:i] intoTag:i];
        }

        y += cellH + 12;
    }

    UILabel *descTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 22)];
    descTitle.text = @"Описание";
    descTitle.font = [UIFont boldSystemFontOfSize:16];
    descTitle.textColor = [UIColor colorWithWhite:0.3 alpha:1.0];
    [self.view addSubview:descTitle];
    [descTitle release];

    y += 26;

    UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 40)];
    desc.text = [_app objectForKey:@"desc"];
    if (!desc.text || desc.text.length == 0) desc.text = @"Описание отсутствует.";
    desc.font = [UIFont systemFontOfSize:14];
    desc.textColor = [UIColor colorWithWhite:0.35 alpha:1.0];
    desc.numberOfLines = 0;
    desc.lineBreakMode = NSLineBreakByWordWrapping;
    CGFloat h = [desc sizeThatFits:CGSizeMake(w - 32, CGFLOAT_MAX)].height;
    desc.frame = CGRectMake(16, y, w - 32, h + 4);
    [self.view addSubview:desc];
    [desc release];

    y += h + 16;

    // Графа «Разработчик»
    NSString *dev = [_app objectForKey:@"developer"];
    if (dev && dev.length > 0) {
        UILabel *devTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 22)];
        devTitle.text = @"Разработчик";
        devTitle.font = [UIFont boldSystemFontOfSize:16];
        devTitle.textColor = [UIColor colorWithWhite:0.3 alpha:1.0];
        [self.view addSubview:devTitle];
        [devTitle release];

        y += 26;

        UILabel *devLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 20)];
        devLabel.text = dev;
        devLabel.font = [UIFont systemFontOfSize:14];
        devLabel.textColor = [UIColor colorWithWhite:0.35 alpha:1.0];
        devLabel.numberOfLines = 0;
        devLabel.lineBreakMode = NSLineBreakByWordWrapping;
        CGFloat devH = [devLabel sizeThatFits:CGSizeMake(w - 32, CGFLOAT_MAX)].height;
        devLabel.frame = CGRectMake(16, y, w - 32, devH + 4);
        devLabel.userInteractionEnabled = YES;

        // Если вписан сайт — по тапу открываем в Safari
        if ([dev hasPrefix:@"http://"] || [dev hasPrefix:@"https://"]) {
            UITapGestureRecognizer *devTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(devTapped:)];
            [devLabel addGestureRecognizer:devTap];
            [devTap release];
        }

        [self.view addSubview:devLabel];
        [devLabel release];

        y += devH + 16;
    }

    UIScrollView *scroll = (UIScrollView *)self.view;
    scroll.contentSize = CGSizeMake(w, y + 40);
}

- (void)devTapped:(UITapGestureRecognizer *)t {
    NSURL *url = [NSURL URLWithString:[_app objectForKey:@"developer"]];
    if (url) [[UIApplication sharedApplication] openURL:url];
}

- (void)loadImage:(NSString *)urlString intoTag:(int)tag {
    if (!urlString || urlString.length < 5) return;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:urlString]]];
        if (img) {
            dispatch_async(dispatch_get_main_queue(), ^{
                UIImageView *v = (UIImageView *)[self.view viewWithTag:500 + tag];
                if (v) v.image = img;
            });
        }
    });
}

- (void)shotTapped:(UITapGestureRecognizer *)t {
    UIImageView *shot = (UIImageView *)t.view;
    if (!shot || !shot.image) return;
    RSShotViewerVC *viewer = [[RSShotViewerVC alloc] initWithImage:shot.image];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:viewer];
    nav.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    [self presentViewController:nav animated:YES completion:nil];
    [nav release];
    [viewer release];
}

// Превращает обычные ссылки на файлы в прямые (где умеем)
- (NSString *)directURLFromString:(NSString *)s {
    if (!s) return s;

    // Google Drive: .../file/d/ID/view?usp=... -> uc?export=download&confirm=t&id=ID
    NSRange marker = [s rangeOfString:@"/file/d/"];
    if (marker.location != NSNotFound) {
        NSString *tail = [s substringFromIndex:NSMaxRange(marker)];
        NSRange slash = [tail rangeOfString:@"/"];
        NSString *fileId = (slash.location != NSNotFound)
            ? [tail substringToIndex:slash.location]
            : tail;
        if (fileId.length > 10) {
            return [NSString stringWithFormat:
                    @"https://drive.google.com/uc?export=download&confirm=t&id=%@",
                    fileId];
        }
    }

    // Яндекс.Диск: ссылка на публичную папку/файл -> прямое скачивание
    if ([s hasPrefix:@"https://yadi.sk/"] || [s hasPrefix:@"https://disk.yandex."]) {
        NSString *direct = [NSString stringWithFormat:
                            @"https://downloader.disk.yandex.ru/preview/api/disk/public.1/download?url=%@",
                            [s stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding]];
        return direct;
    }

    return s;
}


#pragma mark - Скачивание пакета

- (void)downloadTapped {
    NSString *urlString = [_app objectForKey:@"url"];
    if (!urlString || urlString.length < 5) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Нет ссылки"
		urlString = [self directURLFromString:urlString];
                                                        message:@"Для этого приложения пока не задана ссылка на загрузку."
                                                       delegate:nil
                                              cancelButtonTitle:@"Ок"
                                              otherButtonTitles:nil];
        [alert show];
        [alert release];
        return;
    }

    // Папка загрузок (создаём всю цепочку, если её нет)
    NSString *dir = @"/var/mobile/Media/Downloads/RetroStore";
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir
           withIntermediateDirectories:YES
                            attributes:nil
                                 error:nil];
    }

    // Имя файла: Название_версия.расширение
    NSString *safeName = [[[_app objectForKey:@"name"]
        stringByReplacingOccurrencesOfString:@"/" withString:@"_"]
        stringByReplacingOccurrencesOfString:@"\\" withString:@"_"];
    NSString *ext = [urlString pathExtension];
    if (ext.length == 0) ext = @"ipa";
    NSString *ver = [_app objectForKey:@"version"];
    NSString *fileName = (ver && ver.length > 0)
        ? [NSString stringWithFormat:@"%@_%@.%@", safeName, ver, ext]
        : [NSString stringWithFormat:@"%@.%@", safeName, ext];

    NSString *path = [dir stringByAppendingPathComponent:fileName];
    NSURL *url = [NSURL URLWithString:urlString];

    // Индикатор «Скачивание…»
    UIAlertView *progress = [[UIAlertView alloc] initWithTitle:@"Скачивание…"
                                                       message:nil
                                                      delegate:nil
                                             cancelButtonTitle:nil
                                             otherButtonTitles:nil];
    [progress show];
    UIActivityIndicatorView *spin = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    spin.frame = CGRectMake((progress.bounds.size.width - 37) / 2, 45, 37, 37);
    [spin startAnimating];
    [progress addSubview:spin];
    [spin release];
    _progressAlert = progress; // ivar удерживает диалог, пока идёт загрузка

    // Скачивание в фоне, чтобы не подвесить интерфейс
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSData *data = [NSData dataWithContentsOfURL:url];

        dispatch_async(dispatch_get_main_queue(), ^{
            [_progressAlert dismissWithClickedButtonIndex:0 animated:YES];

            NSString *message;

            // Проверки: файл скачался и это действительно пакет, а не страница облака
            BOOL looksOK = NO;
            if (data && data.length > 0) {
                if ([ext caseInsensitiveCompare:@"ipa"] == NSOrderedSame) {
                    // ipa — это zip, начинается с "PK"
                    if (data.length > 4) {
                        const char *bytes = (const char *)[data bytes];
                        looksOK = (bytes[0] == 'P' && bytes[1] == 'K');
                    }
                } else {
                    looksOK = YES; // deb и прочие — проверяем только непустоту
                }
            }

            if (looksOK && [data writeToFile:path atomically:YES]) {
                message = [NSString stringWithFormat:@"Готово!\nРазмер: %.1f МБ\nФайл сохранён:\n%@",
                           data.length / 1048576.0, fileName];
            } else if (data && data.length > 0 && !looksOK) {
                // Сервер отдал не файл, а страницу
                message = @"Сервер вернул не файл, а страницу.\nВ apps.json нужна ПРЯМАЯ ссылка на пакет.";
            } else {
                message = @"Не удалось скачать файл.\nПроверьте интернет и попробуйте снова.";
            }
            [_progressAlert release];
            _progressAlert = nil;

            // Результат показываем чуть позже, чтобы алерты не наехали друг на друга
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.4 * NSEC_PER_SEC),
                           dispatch_get_main_queue(), ^{
                UIAlertView *done = [[UIAlertView alloc] initWithTitle:@"RetroStore"
                                                               message:message
                                                              delegate:nil
                                                     cancelButtonTitle:@"Ок"
                                                     otherButtonTitles:nil];
                [done show];
                [done release];
            });
        });
    });
}

@end
