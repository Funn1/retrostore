#import "RSAppDetailVC.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import "RSInstalled.h"
#import "RSTheme.h"
#import "RSImageCache.h"
#import "RSLang.h"

@interface RSAppDetailVC () <UIAlertViewDelegate>
@end

// Создаёт NSURLRequest в рантайме: на iOS 6 класс живёт в Foundation,
// а новый SDK линкует его к CFNetwork — прямой вызов валил загрузчик
static id RSURLRequestWithURL(NSURL *url) {
    Class c = objc_getClass("NSURLRequest");
    if (!c) {
        dlopen("/System/Library/Frameworks/CFNetwork.framework/CFNetwork", RTLD_LAZY);
        c = objc_getClass("NSURLRequest");
    }
    if (!c) return nil;
    return ((id(*)(id, SEL, id))objc_msgSend)(c, @selector(requestWithURL:), url);
}

// Журнал скачивания: адрес, объём, что реально вернул сервер
#define DOWNLOAD_LOG "/var/mobile/Media/Downloads/RetroStore/download.log"

static void dlog(NSString *line) {
    FILE *f = fopen(DOWNLOAD_LOG, "a");
    if (f) {
        fprintf(f, "%s\n", [line UTF8String]);
        fclose(f);
    }
}

// ID файла Google Drive из ссылки вида .../file/d/ID/view
static NSString *RSDriveID(NSString *s) {
    NSRange fd = [s rangeOfString:@"/file/d/"];
    if (fd.location != NSNotFound) {
        NSString *tail = [s substringFromIndex:NSMaxRange(fd)];
        NSRange slash = [tail rangeOfString:@"/"];
        NSString *fid = (slash.location != NSNotFound)
            ? [tail substringToIndex:slash.location] : tail;
        if (fid.length > 10) return fid;
    }
    // прямая uc-ссылка: выцепляем id= из запроса
    NSRange q = [s rangeOfString:@"id="];
    if (q.location != NSNotFound) {
        NSString *tail = [s substringFromIndex:NSMaxRange(q)];
        NSRange amp = [tail rangeOfString:@"&"];
        NSString *fid = (amp.location != NSNotFound)
            ? [tail substringToIndex:amp.location] : tail;
        if (fid.length > 10) return fid;
    }
    return nil;
}

// Достаёт value= скрытого поля из HTML-страницы подтверждения Drive
static NSString *RSExtractHTMLValue(NSString *html, NSString *field) {
    if (!html || html.length == 0) return nil;
    NSString *needle = [NSString stringWithFormat:@"name=\"%@\" value=\"", field];
    NSRange r = [html rangeOfString:needle];
    if (r.location == NSNotFound) return nil;
    NSString *rest = [html substringFromIndex:NSMaxRange(r)];
    NSRange end = [rest rangeOfString:@"\""];
    if (end.location == NSNotFound) return nil;
    return [rest substringToIndex:end.location];
}

#pragma mark - Круговой прогресс (как в App Store)

// Кольцо с процентами внутри. И кольцо, и метка позиционируются
// из layoutSubviews по одним и тем же координатам — рассинхрон невозможен.
@interface RSCircleProgressView : UIView {
    CAShapeLayer *_bar;
    UILabel *_label;
}
- (void)setProgress:(float)p;
- (void)setLabelText:(NSString *)t;
- (void)updateRingLayout;
@end

@implementation RSCircleProgressView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        // Единственное кольцо: полупрозрачный контур, поверх которого
        // растёт белая дуга прогресса
        _bar = [CAShapeLayer layer];
        _bar.strokeColor = [[UIColor colorWithWhite:1.0 alpha:0.15] CGColor];
        _bar.fillColor = [[UIColor clearColor] CGColor];
        _bar.lineWidth = 5.0;
        _bar.lineCap = kCALineCapRound;
        _bar.strokeStart = 0.0;
        _bar.strokeEnd = 0.0;
        _bar.transform = CATransform3DMakeRotation(-M_PI / 2, 0, 0, 1);
        [self.layer addSublayer:_bar];

        // Метка процентов: точный фрейм задаёт updateRingLayout
        _label = [[UILabel alloc] initWithFrame:CGRectZero];
        _label.textAlignment = NSTextAlignmentCenter;
        _label.textColor = [UIColor whiteColor];
        _label.font = [UIFont boldSystemFontOfSize:19];
        _label.backgroundColor = [UIColor clearColor];
        _label.text = @"0%";
        _label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_label];

        [self updateRingLayout];
    }
    return self;
}

// Кольцо и метка считаются от одних и тех же bounds вью
- (void)updateRingLayout {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat d = (w < h ? w : h) - 12.0;
    if (d < 10) d = 10;
    CGRect box = CGRectMake((w - d) / 2.0, (h - d) / 2.0, d, d);
    _bar.frame = self.bounds;
    _bar.path = [UIBezierPath bezierPathWithOvalInRect:box].CGPath;
    _label.frame = box;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self updateRingLayout];
}

- (void)dealloc {
    [_label release];
    [super dealloc];
}

- (void)setProgress:(float)p {
    if (p < 0) p = 0;
    if (p > 1) p = 1;
    _bar.strokeEnd = p;
    _label.text = [NSString stringWithFormat:@"%.0f%%", p * 100.0];
}

- (void)setLabelText:(NSString *)t {
    _label.text = t;
}

@end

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
    UIButton *_btn;
    UIView *_dlOverlay;          // затемнение с кружком скачивания
    UIView *_installOverlay;     // затемнение со спиннером установки
    RSCircleProgressView *_dlCircle;
    long long _dlExpected;
    long long _dlReceived;
    id _dlConn;
    NSString *_dlPath;
    NSString *_dlExt;
    NSFileHandle *_dlFile;

    // Порядок попыток Drive: 0 — uc-ссылка, 1 — usercontent-ссылка,
    // 2 — uc-ссылка + uuid из страницы подтверждения
    NSString *_dlPrimary;
    NSString *_dlAlt;
    int _dlAttempt;
    UIBackgroundTaskIdentifier _bgTask;   // фоновая задача на время скачивания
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
    [self endKeepAlive];
    [self cancelConnection];
    [_app release];
    [_shots release];
    [_btn release];
    [_dlOverlay release];
    [_dlCircle release];
    [_installOverlay release];
    [_dlFile release];
    [_dlPath release];
    [_dlExt release];
    [_dlPrimary release];
    [_dlAlt release];
    [super dealloc];
}

#pragma mark - Удержание приложения при скачивании

// Фоновая задача: без неё iOS усыпляет приложение сразу при блокировке
// экрана или уходе в фон, и соединение обрывается. С задачей система
// даёт около 10 минут работы в фоне — скачивание успевает дотянуть
- (void)beginKeepAlive {
    if (_bgTask != UIBackgroundTaskInvalid) return;
    UIApplication *app = [UIApplication sharedApplication];
    _bgTask = [app beginBackgroundTaskWithExpirationHandler:^{
        [app endBackgroundTask:_bgTask];
        _bgTask = UIBackgroundTaskInvalid;
    }];
}

- (void)endKeepAlive {
    if (_bgTask != UIBackgroundTaskInvalid) {
        [[UIApplication sharedApplication] endBackgroundTask:_bgTask];
        _bgTask = UIBackgroundTaskInvalid;
    }
}

- (void)loadView {
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    scroll.alwaysBounceVertical = YES;
    scroll.backgroundColor = [RSTheme pageBackground];
    self.view = scroll;
    [scroll release];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CGFloat w = 320;
    BOOL modern = [RSTheme isModern];

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 210)];
    [self.view addSubview:header];
    [header release];

    if (modern) {
        header.backgroundColor = [UIColor whiteColor];
    } else {
        CAGradientLayer *grad = [CAGradientLayer layer];
        grad.frame = CGRectMake(0, 0, w, 210);
        grad.colors = [NSArray arrayWithObjects:
                       (id)[UIColor colorWithRed:0.13 green:0.42 blue:0.83 alpha:1.0].CGColor,
                       (id)[UIColor colorWithRed:0.05 green:0.22 blue:0.55 alpha:1.0].CGColor, nil];
        [self.view.layer insertSublayer:grad atIndex:0];
    }

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(20, 32, 80, 80)];
    icon.layer.cornerRadius = modern ? 22.0 : 16.0;
    icon.clipsToBounds = YES;
    icon.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1.0];
    NSString *iconUrl = [_app objectForKey:@"icon"];
    if (iconUrl && iconUrl.length > 5) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = RSImageForIcon(iconUrl);
            if (img) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    icon.image = img;
                });
            }
        });
    }
    [self.view addSubview:icon];
    [icon release];

    // Название: две строки с переносом по словам, длинные имена
    // («Assassin's Creed Identity») больше не обрезаются в карточке.
    // Для коротких названий текст остаётся одной строкой — вид прежний
    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(114, 32, w - 134, 44)];
    name.text = [_app objectForKey:@"name"];
    name.font = [UIFont boldSystemFontOfSize:19];
    name.numberOfLines = 2;
    name.lineBreakMode = NSLineBreakByWordWrapping;
    name.textColor = modern ? [RSTheme primaryText] : [UIColor whiteColor];
    name.backgroundColor = [UIColor clearColor];
    [self.view addSubview:name];
    [name release];

    // Мета, категория и автор сдвинуты ниже: название занимает место до 76
    UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(114, 82, w - 134, 18)];
    meta.text = [NSString stringWithFormat:@"%@ · %@",
                 [_app objectForKey:@"version"],
                 RSDisplaySize([_app objectForKey:@"size"])];
    meta.font = [UIFont systemFontOfSize:13];
    meta.textColor = modern ? [RSTheme secondaryText] : [UIColor colorWithWhite:0.9 alpha:1.0];
    meta.backgroundColor = [UIColor clearColor];
    [self.view addSubview:meta];
    [meta release];

    UILabel *cat = [[UILabel alloc] initWithFrame:CGRectMake(114, 102, w - 134, 18)];
    cat.text = RSDisplayCategory([_app objectForKey:@"category"]);
    cat.font = [UIFont systemFontOfSize:13];
    cat.textColor = modern ? [RSTheme secondaryText] : [UIColor colorWithWhite:0.75 alpha:1.0];
    cat.backgroundColor = [UIColor clearColor];
    [self.view addSubview:cat];
    [cat release];

    // Автор: берём author, если поле заполнено, иначе запасной developer
    NSString *author = [_app objectForKey:@"author"];
    if (!author || author.length == 0) author = [_app objectForKey:@"developer"];
    if (author && author.length > 0) {
        UILabel *auth = [[UILabel alloc] initWithFrame:CGRectMake(114, 122, w - 134, 14)];
        auth.text = [NSString stringWithFormat:@"Автор: %@", author];
        auth.font = [UIFont systemFontOfSize:12];
        auth.textColor = modern ? [RSTheme secondaryText] : [UIColor colorWithWhite:0.8 alpha:1.0];
        auth.backgroundColor = [UIColor clearColor];
        auth.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.view addSubview:auth];
        [auth release];
    }

    // Кнопка: в современных темах — Custom с фоновой картинкой-заливкой.
    // На iOS 6 это единственный способ гарантированно получить цветной фон
    // и читаемый белый заголовок
    UIButton *btn = [UIButton buttonWithType:(modern ? UIButtonTypeCustom : UIButtonTypeRoundedRect)];
    btn.frame = CGRectMake(114, 150, 150, 34);
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    if (modern) {
        [btn setBackgroundImage:[RSTheme solidImageWithColor:[RSTheme accentColor]]
                        forState:UIControlStateNormal];
        [btn setBackgroundImage:[RSTheme solidImageWithColor:[RSTheme accentColor]]
                        forState:UIControlStateHighlighted];
        btn.layer.cornerRadius = 8.0;
        btn.layer.masksToBounds = YES;
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateHighlighted];
    }
    // Заголовок по умолчанию: приложение не установлено — предлагаем установить
    [btn setTitle:@"УСТАНОВИТЬ" forState:UIControlStateNormal];
    [btn addTarget:self action:@selector(downloadTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:btn];
    _btn = [btn retain];

    // Статус установки: запись в installed.plist верим только вместе
    // с живым пакетом на диске — записи от старых тестов игнорируем
    NSString *instVer = RSInstalledVersionForApp(_app);
    if (instVer && !RSBundleReallyInstalled(_app)) {
        instVer = nil;
    }
    if (instVer) {
        // Установленная версия не старее каталоговой — «УСТАНОВЛЕНО».
        // Раньше при 2.5.0 на телефоне и 2.4.0 в каталоге кнопка упорно
        // предлагала «обновиться» на более старую версию — сравнение
        // было только на равенство, а не «не младше»
        BOOL actual = RSVersionsAtLeast(instVer, [_app objectForKey:@"version"]);
        // Актуальная версия стоит — «УСТАНОВЛЕНО» (тап не запустит скачивание),
        // устаревшая — «ОБНОВИТЬ»
        [btn setTitle:(actual ? @"УСТАНОВЛЕНО" : @"ОБНОВИТЬ") forState:UIControlStateNormal];

        UILabel *st = [[UILabel alloc] initWithFrame:CGRectMake(114, 188, w - 134, 18)];
        st.font = [UIFont systemFontOfSize:12];
        st.backgroundColor = [UIColor clearColor];
        st.text = actual
            ? [NSString stringWithFormat:@"Установлена версия %@", instVer]
            : [NSString stringWithFormat:@"Установлена %@ · доступно обновление", instVer];
        st.textColor = actual
            ? (modern ? [RSTheme secondaryText] : [UIColor colorWithWhite:0.8 alpha:1.0])
            : (modern ? [RSTheme accentColor] : [UIColor yellowColor]);
        [self.view addSubview:st];
        [st release];
    }

    CGFloat y = 226;

    [_shots release];
    _shots = [[_app objectForKey:@"screenshots"] retain];

    if (_shots.count > 0) {
        UILabel *shotsTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 22)];
        shotsTitle.text = @"Скриншоты";
        shotsTitle.font = [UIFont boldSystemFontOfSize:16];
        shotsTitle.textColor = [RSTheme primaryText];
        [self.view addSubview:shotsTitle];
        [shotsTitle release];

        y += 28;

        CGFloat cellW = 150, cellH = 225, gap = 12;
        UIScrollView *shotsScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, y, w, cellH + 4)];
        shotsScroll.showsHorizontalScrollIndicator = NO;
        shotsScroll.contentSize = CGSizeMake(16 + _shots.count * (cellW + gap), cellH);
        shotsScroll.backgroundColor = [RSTheme pageBackground];
        [self.view addSubview:shotsScroll];
        [shotsScroll release];

        for (int i = 0; i < (int)_shots.count; i++) {
            UIImageView *shot = [[UIImageView alloc] initWithFrame:CGRectMake(16 + i * (cellW + gap), 2, cellW, cellH)];
            shot.tag = 500 + i;
            shot.layer.cornerRadius = modern ? 12.0 : 8.0;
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
    descTitle.textColor = [RSTheme primaryText];
    [self.view addSubview:descTitle];
    [descTitle release];

    y += 26;

    UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 40)];
    desc.text = [_app objectForKey:@"desc"];
    if (!desc.text || desc.text.length == 0) desc.text = @"Описание отсутствует.";
    desc.font = [UIFont systemFontOfSize:14];
    desc.textColor = [RSTheme secondaryText];
    desc.numberOfLines = 0;
    desc.lineBreakMode = NSLineBreakByWordWrapping;
    CGFloat h = [desc sizeThatFits:CGSizeMake(w - 32, CGFLOAT_MAX)].height;
    desc.frame = CGRectMake(16, y, w - 32, h + 4);
    [self.view addSubview:desc];
    [desc release];

    y += h + 16;

    // Блок «Разработчик» внизу оставляем только если он не повторяет автора
    NSString *dev = [_app objectForKey:@"developer"];
    if (dev && dev.length > 0 && !(author && [dev isEqualToString:author])) {
        UILabel *devTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 22)];
        devTitle.text = @"Разработчик";
        devTitle.font = [UIFont boldSystemFontOfSize:16];
        devTitle.textColor = [RSTheme primaryText];
        [self.view addSubview:devTitle];
        [devTitle release];

        y += 26;

        UILabel *devLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 20)];
        devLabel.text = dev;
        devLabel.font = [UIFont systemFontOfSize:14];
        devLabel.textColor = [RSTheme secondaryText];
        devLabel.numberOfLines = 0;
        devLabel.lineBreakMode = NSLineBreakByWordWrapping;
        CGFloat devH = [devLabel sizeThatFits:CGSizeMake(w - 32, CGFLOAT_MAX)].height;
        devLabel.frame = CGRectMake(16, y, w - 32, devH + 4);
        devLabel.userInteractionEnabled = YES;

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
        UIImage *img = RSImageForIcon(urlString);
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

#pragma mark - Подготовка ссылок Drive: три уровня обхода

// Каталог хранит ссылку в debUrl; ключ url — на случай старых записей
- (NSString *)downloadURLString {
    NSString *u = [_app objectForKey:@"debUrl"];
    if (!u || u.length < 5) u = [_app objectForKey:@"url"];
    return u;
}

// Основной адрес — uc-ссылка (она стабильнее на iOS 6),
// запасной — usercontent, третий уровень — uuid из страницы подтверждения
- (void)prepareDownloadURLs:(NSString *)raw {
    [_dlPrimary release];
    _dlPrimary = nil;
    [_dlAlt release];
    _dlAlt = nil;
    _dlAttempt = 0;

    if (!raw || raw.length == 0) return;

    NSString *fid = RSDriveID(raw);
    if (fid) {
        _dlPrimary = [[NSString stringWithFormat:
            @"https://drive.google.com/uc?export=download&confirm=t&id=%@", fid] retain];
        _dlAlt = [[NSString stringWithFormat:
            @"https://drive.usercontent.google.com/download?id=%@&export=download&confirm=t", fid] retain];
        return;
    }

    // Всё остальное — прямой адрес, запасной не нужен
    _dlPrimary = [raw retain];
    _dlAlt = [raw retain];
}

- (NSString *)packageExtension {
    NSString *t = [_app objectForKey:@"type"];
    if (t && ([t caseInsensitiveCompare:@"ipa"] == NSOrderedSame ||
              [t caseInsensitiveCompare:@"deb"] == NSOrderedSame)) {
        return [t lowercaseString];
    }
    NSString *urlString = [self downloadURLString];
    NSString *ext = [urlString pathExtension];
    if (ext.length > 0 && ext.length < 5) return [ext lowercaseString];
    return @"ipa";
}

#pragma mark - Скачивание пакета

- (void)showDownloadOverlay {
    [self removeDownloadOverlay];

    UIView *ov = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    ov.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    ov.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
    ov.userInteractionEnabled = YES;

    RSCircleProgressView *circle = [[RSCircleProgressView alloc] initWithFrame:CGRectMake(0, 0, 92, 92)];
    circle.center = CGPointMake(160, 220);
    [ov addSubview:circle];

    UILabel *cap = [[UILabel alloc] initWithFrame:CGRectMake(0, 276, 320, 20)];
    cap.text = @"Скачивание…";
    cap.textAlignment = NSTextAlignmentCenter;
    cap.font = [UIFont systemFontOfSize:14];
    cap.textColor = [UIColor whiteColor];
    cap.backgroundColor = [UIColor clearColor];
    [ov addSubview:cap];
    [cap release];

    [self.view addSubview:ov];

    _dlOverlay = ov;
    _dlCircle = circle;
}

- (void)removeDownloadOverlay {
    if (!_dlOverlay) return;
    [_dlOverlay removeFromSuperview];
    [_dlOverlay release];
    _dlOverlay = nil;
    [_dlCircle release];
    _dlCircle = nil;

    // Скачивание закончилось (успех или ошибка) — гасим удержание
    // и разрешаем экрану гаснуть снова
    [self endKeepAlive];
    [[UIApplication sharedApplication] setIdleTimerDisabled:NO];
}

// Открываем файл заново с нуля: при повторной попытке старое содержимое стирается
- (BOOL)resetDownloadFile {
    if (_dlFile) { [_dlFile closeFile]; [_dlFile release]; _dlFile = nil; }

    NSFileManager *fm = [NSFileManager defaultManager];
    if ([fm fileExistsAtPath:_dlPath]) [fm removeItemAtPath:_dlPath error:nil];
    if (![@"" writeToFile:_dlPath atomically:YES encoding:NSUTF8StringEncoding error:nil]) {
        return NO;
    }
    _dlFile = [[NSFileHandle fileHandleForWritingAtPath:_dlPath] retain];
    _dlReceived = 0;
    _dlExpected = 0;
    return (_dlFile != nil);
}

- (void)downloadTapped {
    // Приложение уже стоит в неустаревшей версии — качать нечего.
    // Кнопка при этом называется «УСТАНОВЛЕНО», но остаётся активной:
    // тап объясняет, почему ничего не происходит
    NSString *instVerNow = RSInstalledVersionForApp(_app);
    if (instVerNow && RSBundleReallyInstalled(_app) &&
        RSVersionsAtLeast(instVerNow, [_app objectForKey:@"version"])) {
        UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Уже установлено"
                                                    message:[NSString stringWithFormat:@"%@ версии %@ стоит на устройстве.",
                                                             [_app objectForKey:@"name"], instVerNow]
                                                   delegate:nil
                                          cancelButtonTitle:@"Ок"
                                          otherButtonTitles:nil];
        [a show];
        [a release];
        return;
    }

    NSString *raw = [self downloadURLString];
    if (!raw || raw.length < 5) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Нет ссылки"
                                                        message:@"Для этого приложения пока не задана ссылка на загрузку."
                                                       delegate:nil
                                              cancelButtonTitle:@"Ок"
                                              otherButtonTitles:nil];
        [alert show];
        [alert release];
        return;
    }

    [self prepareDownloadURLs:raw];
    if (!_dlPrimary) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Нет ссылки"
                                                        message:@"Ссылка на загрузку задана неверно."
                                                       delegate:nil
                                              cancelButtonTitle:@"Ок"
                                              otherButtonTitles:nil];
        [alert show];
        [alert release];
        return;
    }

    NSString *dir = @"/var/mobile/Media/Downloads/RetroStore";
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir
           withIntermediateDirectories:YES
                            attributes:nil
                                 error:nil];
    }

    NSString *safeName = [[[[[_app objectForKey:@"name"]
        stringByReplacingOccurrencesOfString:@"/" withString:@"_"]
        stringByReplacingOccurrencesOfString:@"\\" withString:@"_"]
        stringByReplacingOccurrencesOfString:@"'" withString:@"_"]
        stringByReplacingOccurrencesOfString:@"\"" withString:@"_"];

    NSString *ext = [self packageExtension];
    NSString *ver = [_app objectForKey:@"version"];
    NSString *fileName = (ver && ver.length > 0)
        ? [NSString stringWithFormat:@"%@_%@.%@", safeName, ver, ext]
        : [NSString stringWithFormat:@"%@.%@", safeName, ext];

    [_dlPath release];
    _dlPath = [[dir stringByAppendingPathComponent:fileName] retain];
    [_dlExt release];
    _dlExt = [ext retain];

    dlog([NSString stringWithFormat:@"download: %@ — пробуем %@", safeName, _dlPrimary]);

    if (![self resetDownloadFile]) {
        UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Ошибка"
                                                    message:@"Нет доступа к папке загрузок."
                                                   delegate:nil
                                          cancelButtonTitle:@"Ок"
                                          otherButtonTitles:nil];
        [a show];
        [a release];
        return;
    }

    // Удержание приложения: фоновая задача не даёт iOS усыпить процесс
    // при блокировке экрана или кнопке Home, а запрет простоя не гасит
    // экран — для больших файлов это надёжнее 10-минутной фоновой задачи
    [self beginKeepAlive];
    [[UIApplication sharedApplication] setIdleTimerDisabled:YES];

    [self showDownloadOverlay];
    [self startDownloadWithURL:[NSURL URLWithString:_dlPrimary]];
}

- (void)startDownloadWithURL:(NSURL *)url {
    Class connClass = objc_getClass("NSURLConnection");
    if (!connClass) {
        dlopen("/System/Library/Frameworks/CFNetwork.framework/CFNetwork", RTLD_LAZY);
        connClass = objc_getClass("NSURLConnection");
    }

    id req = RSURLRequestWithURL(url);

    if (!connClass || !req) {
        [self fallbackDownload:url];
        return;
    }

    SEL initSel = NSSelectorFromString(@"initWithRequest:delegate:startImmediately:");
    id conn = ((id(*)(id, SEL))objc_msgSend)(connClass, @selector(alloc));

    if (![conn respondsToSelector:initSel]) {
        [conn release];
        [self fallbackDownload:url];
        return;
    }

    conn = ((id(*)(id, SEL, id, id, BOOL))objc_msgSend)(conn, initSel, req, self, YES);
    _dlConn = conn;
}

- (void)cancelConnection {
    if (_dlConn) {
        ((void(*)(id, SEL))objc_msgSend)(_dlConn, @selector(cancel));
        [_dlConn release];
        _dlConn = nil;
    }
}

- (void)fallbackDownload:(NSURL *)url {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSData *data = [NSData dataWithContentsOfURL:url];
        if (data && data.length > 0 && _dlFile) {
            [_dlFile seekToFileOffset:0];
            [_dlFile writeData:data];
            _dlReceived = (long long)data.length;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (_dlReceived > 0) {
                [self finishDownload];
            } else {
                [self removeDownloadOverlay];
                [self showDelayedAlertWithTitle:@"Ошибка"
                                         message:@"Не удалось скачать файл.\nПроверьте интернет и попробуйте снова."
                                         buttons:nil];
            }
        });
    });
}

- (void)connection:(id)conn didReceiveResponse:(id)resp {
    long long expected = [resp expectedContentLength];
    _dlExpected = (expected > 0) ? expected : 0;
    _dlReceived = 0;

    NSString *mime = [(NSHTTPURLResponse *)resp MIMEType];
    dlog([NSString stringWithFormat:@"download: ответ код=%d, тип=%@, ожидается %lld байт",
          (int)[(NSHTTPURLResponse *)resp statusCode],
          (mime ? mime : @"?"), expected]);

    [self updateProgressUI];
}

- (void)connection:(id)conn didReceiveData:(NSData *)data {
    @try {
        [_dlFile writeData:data];
        _dlReceived += (long long)data.length;
    } @catch (NSException *e) {
        [self cancelConnection];
    }
    [self updateProgressUI];
}

- (void)updateProgressUI {
    if (!_dlCircle) return;
    if (_dlExpected > 0) {
        float p = (float)_dlReceived / (float)_dlExpected;
        if (p > 1.0) p = 1.0;
        [_dlCircle setProgress:p];
    } else {
        [_dlCircle setLabelText:[NSString stringWithFormat:@"%.0f МБ", _dlReceived / 1048576.0]];
    }
}

- (void)connectionDidFinishLoading:(id)conn {
    [self finishDownload];
}

- (void)connection:(id)conn didFailWithError:(NSError *)err {
    dlog([NSString stringWithFormat:@"download: ошибка сети %@ (домен %@, код %ld)",
          err.localizedDescription ? err.localizedDescription : @"?",
          err.domain, (long)err.code]);

    // Сеть оборвалась на основном адресе — пробуем запасной, прежде чем сдаваться
    if (_dlAttempt == 0 && _dlAlt && ![_dlAlt isEqualToString:_dlPrimary]) {
        _dlAttempt = 1;
        [_dlPrimary release];
        _dlPrimary = [_dlAlt retain];
        dlog([NSString stringWithFormat:@"download: повтор через %@", _dlPrimary]);
        if ([self resetDownloadFile]) {
            [self cancelConnection];
            [self startDownloadWithURL:[NSURL URLWithString:_dlPrimary]];
            return;
        }
    }

    [self cancelConnection];
    [self removeDownloadOverlay];
    [self showDelayedAlertWithTitle:@"Ошибка"
                             message:@"Не удалось скачать файл.\nПроверьте интернет и попробуйте снова."
                             buttons:nil];
}

// Первый байт '<' — это страница, а не пакет
- (BOOL)headLooksLikeHTML:(NSData *)head {
    if (head.length == 0) return NO;
    const char *b = (const char *)[head bytes];
    return (b && b[0] == '<');
}

- (void)finishDownload {
    // Соединение закончено — гасим его немедленно, чтобы ничего не тикало под диалогом
    [self cancelConnection];

    if (_dlFile) { [_dlFile closeFile]; [_dlFile release]; _dlFile = nil; }

    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:_dlPath error:nil];
    unsigned long long sz = attrs ? [attrs fileSize] : 0;

    NSData *head = nil;
    if (sz > 0) {
        NSFileHandle *rh = [NSFileHandle fileHandleForReadingAtPath:_dlPath];
        head = [rh readDataOfLength:16];
        [rh closeFile];
    }

    // Настоящий пакет — это всегда мегабайты; страница — крошечная.
    // Большой файл предлагаем установить без строгой сигнатуры:
    // окно установки должно появляться всегда, когда файл скачался по-настоящему
    BOOL bigEnough = (sz > 1048576);

    // Строгая проверка только для небольших файлов: ipa — zip (PK), deb — ar-архив
    BOOL looksOK = bigEnough;
    if (!looksOK && sz > 8 && head.length >= 7) {
        if ([_dlExt caseInsensitiveCompare:@"ipa"] == NSOrderedSame) {
            const char *b = (const char *)[head bytes];
            looksOK = (b && b[0] == 'P' && b[1] == 'K');
        } else {
            NSData *sig = [NSData dataWithBytes:"!<arch>" length:7];
            looksOK = [[head subdataWithRange:NSMakeRange(0, 7)] isEqualToData:sig];
        }
    }

    if (looksOK) {
        dlog([NSString stringWithFormat:@"download: файл скачан (%llu байт), окно установки", sz]);
        [self removeDownloadOverlay];
        [self showInstallConfirm];
        return;
    }

    // Пришла страница подтверждения Drive: в ней скрытое поле uuid.
    // Собираем настоящую ссылку скачивания с этим uuid — так обходит
    // экран «файл слишком большой для проверки на вирусы»
    if (sz > 0 && [self headLooksLikeHTML:head]) {
        dlog([NSString stringWithFormat:@"download: пришла страница подтверждения, попытка %d", _dlAttempt]);

        NSString *html = [NSString stringWithContentsOfFile:_dlPath
                                                   encoding:NSUTF8StringEncoding error:nil];
        NSString *uuid = RSExtractHTMLValue(html, @"uuid");
        NSString *fid = RSDriveID(_dlPrimary);
        if (!fid) fid = RSDriveID([self downloadURLString]);

        if (uuid.length > 0 && fid && _dlAttempt < 2) {
            _dlAttempt = 2;
            [_dlPrimary release];
            _dlPrimary = [[NSString stringWithFormat:
                @"https://drive.usercontent.google.com/download?id=%@&export=download&confirm=t&uuid=%@",
                fid, uuid] retain];
            dlog([NSString stringWithFormat:@"download: повтор с uuid через %@", _dlPrimary]);
            if ([self resetDownloadFile]) {
                [self showDownloadOverlay];
                [self startDownloadWithURL:[NSURL URLWithString:_dlPrimary]];
                return;
            }
        }
    }

    [self removeDownloadOverlay];

    if (sz > 0) {
        dlog([NSString stringWithFormat:@"download: не пакет, %llu байт, адрес %@", sz, _dlPrimary]);
        [self showDelayedAlertWithTitle:@"Ошибка"
                                 message:[NSString stringWithFormat:@"Сервер вернул не файл, а страницу.\nАдрес: %@",
                                          [_dlPrimary substringToIndex:(_dlPrimary.length > 80 ? 80 : _dlPrimary.length)]]
                                 buttons:nil];
    } else {
        [self showDelayedAlertWithTitle:@"Ошибка"
                                 message:@"Не удалось скачать файл.\nПроверьте интернет и попробуйте снова."
                                 buttons:nil];
    }
}

- (void)showDelayedAlertWithTitle:(NSString *)title
                           message:(NSString *)message
                           buttons:(NSArray *)buttons {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.4 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        UIAlertView *done = [[UIAlertView alloc] initWithTitle:title
                                                       message:message
                                                      delegate:(buttons ? self : nil)
                                             cancelButtonTitle:(buttons ? [buttons objectAtIndex:0] : @"Ок")
                                             otherButtonTitles:nil];
        if (buttons.count > 1) {
            for (int i = 1; i < (int)buttons.count; i++) {
                [done addButtonWithTitle:[buttons objectAtIndex:i]];
            }
            done.tag = 1;
        }
        [done show];
        [done release];
    });
}

#pragma mark - Окно «Установить / Отмена»

- (void)showInstallConfirm {
    UIAlertView *al = [[UIAlertView alloc] initWithTitle:@"Установить приложение?"
                                                 message:[NSString stringWithFormat:@"%@\nВерсия %@ · %@",
                                                          [_app objectForKey:@"name"],
                                                          [_app objectForKey:@"version"],
                                                          [_app objectForKey:@"size"]]
                                                delegate:self
                                       cancelButtonTitle:@"Отмена"
                                       otherButtonTitles:@"Установить", nil];
    al.tag = 2;
    [al show];
    [al release];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag == 2) {
        if (buttonIndex == 1) {
            [self installPackage];
        } else {
            if (_dlPath) {
                [[NSFileManager defaultManager] removeItemAtPath:_dlPath error:nil];
            }
        }
        return;
    }

    if (alertView.tag == 1) {
        if (buttonIndex == 0) {
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                system("reboot");
            });
        }
    }
}

#pragma mark - Установка скачанного пакета

// Спиннер установки: простой оверлей, никаких алертов без кнопок
// и dismissWithClickedButtonIndex — известный источник вылетов на iOS 6
- (void)showInstallOverlay {
    [self removeInstallOverlay];

    UIView *ov = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    ov.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    ov.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
    ov.userInteractionEnabled = YES;

    UIActivityIndicatorView *spin = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    spin.center = CGPointMake(160, 220);
    [spin startAnimating];
    [ov addSubview:spin];
    [spin release];

    UILabel *cap = [[UILabel alloc] initWithFrame:CGRectMake(0, 256, 320, 20)];
    cap.text = @"Установка…";
    cap.textAlignment = NSTextAlignmentCenter;
    cap.font = [UIFont systemFontOfSize:14];
    cap.textColor = [UIColor whiteColor];
    cap.backgroundColor = [UIColor clearColor];
    [ov addSubview:cap];
    [cap release];

    [self.view addSubview:ov];
    _installOverlay = ov;
}

- (void)removeInstallOverlay {
    if (!_installOverlay) return;
    [_installOverlay removeFromSuperview];
    [_installOverlay release];
    _installOverlay = nil;
}

- (void)installPackage {
    NSString *path = _dlPath;
    if (!path || ![[NSFileManager defaultManager] fileExistsAtPath:path]) {
        [self showDelayedAlertWithTitle:@"Ошибка" message:@"Скачанный файл не найден." buttons:nil];
        return;
    }

    NSString *cmd = nil;
    NSString *ext = [_dlExt lowercaseString];
    NSFileManager *fm = [NSFileManager defaultManager];

    if ([ext isEqualToString:@"deb"] || [ext isEqualToString:@"ipa"]) {
        // Хелпер с setuid выполняет установку от root
        NSString *helper = @"/Applications/RetroStore.app/RetroHelper";
        BOOL isDir = NO;
        if ([fm fileExistsAtPath:helper isDirectory:&isDir] && isDir) {
            // Старые сборки клали хелпер как папку с бинарником внутри
            NSString *inner = [helper stringByAppendingPathComponent:@"RetroHelper"];
            if ([fm fileExistsAtPath:inner]) {
                helper = inner;
            } else {
                [self showDelayedAlertWithTitle:@"Хелпер не найден"
                        message:@"Внутри папки RetroHelper нет бинарника — установите последнюю версию RetroStore (deb)."
                        buttons:nil];
                return;
            }
        } else if (![fm fileExistsAtPath:helper]) {
            [self showDelayedAlertWithTitle:@"Хелпер не найден"
                    message:@"Не найден RetroHelper — установите последнюю версию RetroStore (deb)."
                    buttons:nil];
            return;
        }

        // Передаём хелперу идентификатор и версию — он запишет их в installed.plist
        NSString *ident = [_app objectForKey:@"bundle"];
        if (!ident || ident.length == 0) ident = [_app objectForKey:@"bundleId"];
        if (!ident || ident.length == 0) ident = [_app objectForKey:@"id"];
        if (!ident || ident.length == 0) ident = [_app objectForKey:@"name"];
        NSString *ver = [_app objectForKey:@"version"];
        if (!ver || ver.length == 0) ver = @"1.0";
        RSLogLine([NSString stringWithFormat:@"установка: %@ хелпер %@, id=%@, ver=%@", path, helper, ident, ver]);
        cmd = [NSString stringWithFormat:@"%@ '%@' '%@' '%@'", helper, path, ident, ver];
    } else {
        [self showDelayedAlertWithTitle:@"Неизвестный формат"
                                message:@"RetroStore умеет устанавливать файлы .deb и .ipa."
                                buttons:nil];
        return;
    }

    [self showInstallOverlay];

    // Установка в фоне
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        int rc = system([cmd UTF8String]);

        // Иконка появляется сразу, а не через минуту
        if (rc == 0) {
            system("uicache");
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            [self removeInstallOverlay];

            if (rc == 0) {
                // Пересобираем индекс: приложение теперь реально лежит на диске.
                // Без этого карточка и списки продолжают пользоваться кэшем,
                // собранным до установки
                RSInstalledReloadCache();

                // Сообщаем всем, что набор установленных изменился:
                // вкладка «Установленные» обновится сразу, без перезапуска
                [[NSNotificationCenter defaultCenter] postNotificationName:RSInstalledChangedNotification
                                                                    object:nil];

                // Кнопка сразу показывает, что приложение установлено
                [_btn setTitle:@"УСТАНОВЛЕНО" forState:UIControlStateNormal];

                [self showDelayedAlertWithTitle:@"Установлено!"
                                         message:@"Перезагрузить устройство сейчас?"
                                         buttons:[NSArray arrayWithObjects:@"Перезагрузить", @"Позже", nil]];
            } else {
                // Читаем настоящий вывод хелпера из лога
                NSString *log = [NSString stringWithContentsOfFile:
                                 @"/var/mobile/Media/Downloads/RetroStore/install.log"
                                encoding:NSUTF8StringEncoding error:nil];
                NSString *tail = log;
                if (log.length > 300) {
                    tail = [log substringFromIndex:log.length - 300];
                }
                [self showDelayedAlertWithTitle:@"Установка не удалась"
                        message:[NSString stringWithFormat:@"Код: %d\nФайл: %@\n\n%@", rc, path,
                                 (tail && tail.length > 0) ? tail : @"Лог хелпера пуст"]
                        buttons:nil];
            }
        });
    });
}

@end
