//
//  RSHomeVC.m
//  RetroStore
//

#import "RSHomeVC.h"
#import "RSDataStore.h"
#import "RSAppDetailVC.h"
#import "RSTheme.h"
#import "RSInstalled.h"
#import "RSImageCache.h"

#pragma mark - Иконки шапки: лупа и три точки, два стиля

static UIImage *RSDrawSearchIcon(UIColor *color, BOOL flat) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(24, 24), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();

    CGContextSetStrokeColorWithColor(c, color.CGColor);
    CGContextSetLineCap(c, kCGLineCapRound);
    CGContextSetLineWidth(c, flat ? 2.0 : 2.6);

    // Кольцо лупы
    CGContextAddEllipseInRect(c, CGRectMake(4.5, 4.5, 11.0, 11.0));
    CGContextStrokePath(c);

    // Ручка
    CGContextMoveToPoint(c, 14.2, 14.2);
    CGContextAddLineToPoint(c, 20.5, 20.5);
    CGContextStrokePath(c);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *RSDrawDotsIcon(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(24, 24), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();

    CGContextSetFillColorWithColor(c, color.CGColor);
    CGContextFillEllipseInRect(c, CGRectMake(4, 10, 4, 4));
    CGContextFillEllipseInRect(c, CGRectMake(10, 10, 4, 4));
    CGContextFillEllipseInRect(c, CGRectMake(16, 10, 4, 4));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// Цвет иконок шапки: классика — белые на синей полосе, Flat — голубые на белой
static UIColor *RSNavIconColor(void) {
    return [RSTheme isModern] ? [RSTheme accentColor] : [UIColor whiteColor];
}

@interface RSHomeVC () <UISearchBarDelegate, UIScrollViewDelegate, UITableViewDataSource, UITableViewDelegate, UIGestureRecognizerDelegate>
@end

@implementation RSHomeVC {
    UIScrollView *_slider;
    UIPageControl *_dots;
    UIView *_header;
    NSTimer *_timer;
    UITableView *_table;
    NSArray *_featured;
    NSArray *_list;
    UILabel *_empty;
    UIView *_searchHeader;
    UISearchBar *_search;
    NSMutableArray *_filtered;
    NSMutableDictionary *_pendingIcons; // какой URL ждёт каждая иконка
    BOOL _searching;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [RSTheme pageBackground];

    _pendingIcons = [[NSMutableDictionary alloc] init];
    _filtered = [[NSMutableArray alloc] init];

    CGFloat w = self.view.bounds.size.width;

    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _table.delegate = self;
    _table.dataSource = self;
    _table.separatorColor = [UIColor colorWithRed:0.88 green:0.89 blue:0.91 alpha:1.0];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundView = nil; // иначе iOS 6 может нарисовать чёрное
    _table.backgroundColor = [RSTheme pageBackground];
    [self.view addSubview:_table];
    [_table release]; // дальше таблицу держит self.view

    // Шапка со слайдером — владеем ею сами, таблице только отдаём показывать
    _header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 210)];
    _header.backgroundColor = [RSTheme pageBackground];

    _slider = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, 180)];
    _slider.pagingEnabled = YES;
    _slider.showsHorizontalScrollIndicator = NO;
    _slider.delegate = self;
    _slider.tag = 100;
    [_header addSubview:_slider];
    [_slider release];

    _dots = [[UIPageControl alloc] initWithFrame:CGRectMake(0, 182, w, 20)];
    _dots.currentPageIndicatorTintColor = [RSTheme accentColor];
    [_header addSubview:_dots];
    [_dots release];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(sliderTapped:)];
    // Делегат нужен, чтобы тап-жест не глотал нажатия кнопки «Скачать»
    // внутри слайда: по умолчанию жест отменяет касания любых вложенных view.
    tap.delegate = self;
    [_slider addGestureRecognizer:tap];
    [tap release];

    // Шапка поиска: строка с кнопкой «Отмена»
    _searchHeader = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    _searchHeader.backgroundColor = [RSTheme pageBackground];

    _search = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    _search.placeholder = @"Поиск приложments";
    _search.delegate = self;
    _search.autocorrectionType = UITextAutocorrectionTypeNo;
    _search.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _search.showsCancelButton = YES;
    [_searchHeader addSubview:_search];
    [_search release];

    // По умолчанию показываем слайдер (ссылку владеем сами, не отпускаем)
    _table.tableHeaderView = _header;

    _empty = [[UILabel alloc] initWithFrame:CGRectMake(0, 120, w, 60)];
    _empty.textAlignment = NSTextAlignmentCenter;
    _empty.textColor = [RSTheme secondaryText];
    _empty.hidden = YES;
    [self.view addSubview:_empty];
    [_empty release]; // дальше надпись держит self.view

    [self updateBarButtons];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(catalogUpdated:)
                                                 name:RSCatalogUpdatedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];

    // Загрузка каталога ДО первого refresh: стор сам заполняет _apps/_featuredApps
    [self loadCatalog];

    [self refresh];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_timer invalidate];
    [_timer release];
    // ВАЖНО: _table и _empty здесь НЕ освобождаем — их release уже был
    // в viewDidLoad, повторный приводил бы к over-release.
    [_header release];
    [_searchHeader release];
    [_search release];
    [_featured release];
    [_list release];
    [_filtered release];
    [_pendingIcons release];
    [super dealloc];
}

// Запускает загрузку каталога. ВАЖНО: стор сам записывает каталог и избранные
// (storeApps внутри RSDataStore) — повторные setAllApps/setFeaturedApps здесь
// больше не нужны. Блок копируется стором на кучу и удерживает self, пока
// выполняется — до вызова refresh VC гарантированно жив.
// __unsafe_unretained под MRC: __weak без ARC недоступен.
- (void)loadCatalog {
    __unsafe_unretained RSHomeVC *weakSelf = self;
    [RSDataStore loadCatalogWithCompletion:^(NSArray *apps, NSError *error) {
        RSHomeVC *strongSelf = weakSelf;
        if (!strongSelf) return;
        [strongSelf refresh];
    }];
}

// Кнопки шапки пересоздаются в стиле активной темы — вызывается и на старте,
// и на смене темы
- (void)updateBarButtons {
    UIColor *col = RSNavIconColor();

    UIBarButtonItem *dots = [[UIBarButtonItem alloc] initWithImage:RSDrawDotsIcon(col)
                                                            style:UIBarButtonItemStylePlain
                                                           target:self
                                                           action:@selector(showAbout)];
    self.navigationItem.rightBarButtonItem = dots;
    [dots release];

    UIBarButtonItem *searchBtn = [[UIBarButtonItem alloc] initWithImage:RSDrawSearchIcon(col, [RSTheme isModern])
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(openSearch)];
    self.navigationItem.leftBarButtonItem = searchBtn;
    [searchBtn release];
}

// Окно «о программе и сборке» — открывается кнопкой «три точки»
- (void)showAbout {
    NSString *ver = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"CFBundleVersion"];
    NSString *msg = [NSString stringWithFormat:
                     @"RetroStore — магазин приложений для iOS 6.\nАвтор: Funn\nВерсия сборки: %@",
                     ver ? ver : @"1.0"];
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"О программе"
                                                    message:msg
                                               delegate:nil
                                      cancelButtonTitle:@"Закрыть"
                                      otherButtonTitles:nil];
    [alert show];
    [alert release];
}

- (void)catalogUpdated:(NSNotification *)n {
    [self refresh];
}

- (void)themeChanged:(NSNotification *)n {
    // Фон, акценты и иконки шапки обновляем сразу
    self.view.backgroundColor = [RSTheme pageBackground];
    _table.backgroundColor = [RSTheme pageBackground];
    _header.backgroundColor = [RSTheme pageBackground];
    _searchHeader.backgroundColor = [RSTheme pageBackground];
    _dots.currentPageIndicatorTintColor = [RSTheme accentColor];
    _empty.textColor = [RTheme secondaryText];
    [self updateBarButtons];
    [self refresh];
}

- (void)refresh {
    RSDataStore *store = [RSDataStore sharedStore];

    [_timer invalidate];
    [_timer release];
    _timer = nil;

    [_featured release];
    _featured = [[store featuredApps] retain];

    [_list release];
    _list = [[store allApps] retain];

    // При открытом поиске надпись «Загрузка каталога…» не показываем —
    // её состояние управляется только из refilter
    if (!_searching) {
        _empty.text = @"Загрузка каталога…";
        _empty.hidden = _list.count > 0;
    }

    CGFloat w = self.view.bounds.size.width;
    _header.frame = CGRectMake(0, 0, w, 210);
    _slider.frame = CGRectMake(0, 0, w, 180);
    _dots.frame = CGRectMake(0, 182, w, 20);
    _slider.contentSize = CGSizeMake(w * _featured.count, 180);
    NSArray *old = [[_slider subviews] copy];
    for (UIView *v in old) [v removeFromSuperview];
    [old release];

    for (int i = 0; i < (int)_featured.count; i++) {
        NSDictionary *app = [_featured objectAtIndex:i];
        UIView *slide = [[UIView alloc] initWithFrame:CGRectMake(w * i, 0, w, 180)];
        slide.tag = i + 1;

        if ([RSTheme isModern]) {
            // Flat: плоский слайд цвета акцента, без градиента
            slide.backgroundColor = [RSTheme accentColor];
        } else {
            CAGradientLayer *grad = [CAGradientLayer layer];
            grad.frame = slide.bounds;
            grad.colors = [NSArray arrayWithObjects:
                           (id)[UIColor colorWithRed:0.13 green:0.42 blue:0.83 alpha:1.0].CGColor,
                           (id)[UIColor colorWithRed:0.05 green:0.22 blue:0.55 alpha:1.0].CGColor, nil];
            [slide.layer insertSublayer:grad atIndex:0];
        }

        UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(w - 92, 40, 72, 72)];
        icon.layer.cornerRadius = [RSTheme isModern] ? 17.0 : 14.0;
        icon.clipsToBounds = YES;
        icon.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.25];
        [self loadImage:[app objectForKey:@"icon"] intoView:icon];
        [slide addSubview:icon];
        [icon release];

        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(16, 36, w - 120, 24)];
        name.text = [app objectForKey:@"name"];
        name.font = [UIFont boldSystemFontOfSize:19];
        name.textColor = [UIColor whiteColor];
        name.backgroundColor = [UIColor clearColor];
        [slide addSubview:name];
        [name release];

        UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(16, 62, w - 120, 18)];
        sub.text = [NSString stringWithFormat:@"%@ · %@", [app objectForKey:@"category"], [app objectForKey:@"size"]];
        sub.font = [UIFont systemFontOfSize:13];
        sub.textColor = [UIColor colorWithWhite:0.9 alpha:1.0];
        sub.backgroundColor = [UIColor clearColor];
        [slide addSubview:sub];
        [sub release];

        // Описание приложения (до 3 строк — ниже остаётся место кнопке)
        NSString *descText = [app objectForKey:@"desc"];
        if (descText && descText.length > 0) {
            UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, 84, w - 120, 56)];
            desc.text = descText;
            desc.font = [UIFont systemFontOfSize:12];
            desc.textColor = [UIColor colorWithWhite:0.85 alpha:1.0];
            desc.backgroundColor = [UIColor clearColor];
            diff.numberOfLines = 3;
            desc.lineBreakMode = NSLineBreakByTruncatingTail;
            [slide addSubview:desc];
            [desc release];
        }

        // Кнопка «Скачать»: тег 1000 + индекс слайда, по нему в
        // sliderDownload: находим запись приложения.
        // ВАЖНО: тип Custom, а не RoundedRect — на iOS 6 системная
        // «стеклянная» кнопка рисует свой белый фон и прячет белый текст.
        UIButton *dl = [UIButton buttonWithType:UIButtonTypeCustom];
        dl.frame = CGRectMake(16, 144, 110, 30);
        [dl setTitle:@"Скачать" forState:UIControlStateNormal];
        dl.titleLabel.font = [UIFont boldSystemFontOfSize:15];
        [dl setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [dl setTitleShadowColor:[UIColor colorWithWhite:0.0 alpha:0.4]
                       forState:UIControlStateNormal];
        dl.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.30];
        dl.layer.cornerRadius = 6.0;
        dl.clipsToBounds = YES;
        dl.tag = 1000 + i;
        [dl addTarget:self action:@selector(sliderDownload:) forControlEvents:UIControlEventTouchUpInside];
        [slide addSubview:dl];

        [_slider addSubview:slide];
        [slide release];
    }

    _dots.numberOfPages = _featured.count;
    _dots.currentPage = 0;

    // Показываем актуальную шапку (объекты живы, потому что владеем ими)
    _table.tableHeaderView = _searching ? _searchHeader : _header;
    [_table reloadData];

    if (_featured.count > 1) {
        _timer = [[NSTimer scheduledTimerWithTimeInterval:4.0
                                                   target:self
                                                 selector:@selector(autoScroll)
                                                 userInfo:nil
                                                  repeats:YES] retain];
    }
}

// Тап-жест не должен начинаться на UIButton — иначе кнопка «Скачать»
// никогда не получит своё нажатие
- (BOOL)gestureRecognizer:shouldReceiveTouch: ... (truncated)

@end
