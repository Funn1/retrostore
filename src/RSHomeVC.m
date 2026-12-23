//
//  RSHomeVC.m
//  RetroStore
//

#import "RSHomeVC.h"
#import "RSDataStore.h"
#import "RSAppDetailVC.h"
#import "RSTheme.h"
#import "RSLang.h"
#import "RSInstalled.h"
#import "RSImageCache.h"

// Задержка на слайде перед автопрокруткой, секунд
#define RS_SLIDER_INTERVAL 7.0

// Максимум слайдов: 8 страниц
#define RS_FRESH_LIMIT 8

#pragma mark - Иконки шапки: лупа и три точки, два стиля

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
    // Делегат нужен, чтобы тап-жест не глотал нажатия кнопки «Установить»
    // внутри слайда: по умолчанию жест отменяет касания любых вложенных view.
    tap.delegate = self;
    [_slider addGestureRecognizer:tap];
    [tap release];

    // Шапка поиска: строка с кнопкой «Отмена»
    _searchHeader = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    _searchHeader.backgroundColor = [RSTheme pageBackground];

    _search = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    _search.placeholder = RSSTR(@"Поиск приложений", @"Search apps");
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

#pragma mark - Автопрокрутка слайдера

// Пауза автопрокрутки
- (void)stopAutoTimer {
    [_timer invalidate];
    [_timer release];
    _timer = nil;
}

// Запуск автопрокрутки: только когда есть хотя бы 2 слайда и не открыт поиск
- (void)startAutoTimer {
    [self stopAutoTimer];
    if (_featured.count > 1 && !_searching) {
        _timer = [[NSTimer scheduledTimerWithTimeInterval:RS_SLIDER_INTERVAL
                                                   target:self
                                                 selector:@selector(autoScroll)
                                                 userInfo:nil
                                                  repeats:YES] retain];
    }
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
}


// Окно «о программе и сборке» — открывается кнопкой «три точки»
- (void)showAbout {
    NSString *ver = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"CFBundleVersion"];
    NSString *msg = [NSString stringWithFormat:
                     @"%@\n%@: Funn\n%@: %@",
                     RSSTR(@"RetroStore — магазин приложений для iOS 6.",
                           @"RetroStore — app store for iOS 6."),
                     RSSTR(@"Автор", @"Author"),
                     RSSTR(@"Версия сборки", @"Build version"),
                     ver ? ver : @"1.0"];
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:RSSTR(@"О программе", @"About")
                                                    message:msg
                                               delegate:nil
                                      cancelButtonTitle:RSSTR(@"Закрыть", @"Close")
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
    _empty.textColor = [RSTheme secondaryText];
    [self updateBarButtons];
    [self refresh];
}

#pragma mark - Свежие добавления для слайдера

// Выбирает свежие добавленные приложения из каталога.
// Если в записях есть поле с датой (added / date / timestamp) — сортируем
// по нему, новые первыми. Если поля нет — берём последние N записей
// каталога в обратном порядке: новые дописываются в конец JSON,
// значит хвост массива и есть самое свежее.
- (NSArray *)freshApps {
    NSArray *all = [[RSDataStore sharedStore] allApps];
    if (all.count == 0) return [NSArray array];

    // Ищем, есть ли в каталоге поле даты
    NSString *dateKey = nil;
    for (NSDictionary *app in all) {
        if (![app isKindOfClass:[NSDictionary class]]) continue;
        id v = [app objectForKey:@"added"];
        if (v) { dateKey = @"added"; break; }
        v = [app objectForKey:@"date"];
        if (v) { dateKey = @"date"; break; }
        v = [app objectForKey:@"timestamp"];
        if (v) { dateKey = @"timestamp"; break; }
    }

    NSArray *fresh = nil;

    if (dateKey) {
        // Сортировка по убыванию даты. Числовые значения (unix-time)
        // сравниваем как числа, строки (ISO-даты вида 2024-05-01)
        // — как строки: лексикографический порядок ISO совпадает
        // с хронологическим
        fresh = [all sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
            id va = [a objectForKey:dateKey];
            id vb = [b objectForKey:dateKey];
            if (va == nil && vb == nil) return NSOrderedSame;
            if (va == nil) return NSOrderedDescending; // без даты — в конец
            if (vb == nil) return NSOrderedAscending;

            BOOL numeric = [va isKindOfClass:[NSNumber class]] || [vb isKindOfClass:[NSNumber class]];
            if (numeric) {
                double da = [va doubleValue];
                double db = [vb doubleValue];
                if (da > db) return NSOrderedAscending;  // новое раньше
                if (da < db) return NSOrderedDescending;
                return NSOrderedSame;
            }
            return [vb compare:va]; // строка: большее (новее) раньше
        }];
    } else {
        // Поля даты нет: хвост каталога, развёрнутый — новые первыми
        NSMutableArray *rev = [NSMutableArray array];
        NSInteger total = (NSInteger)all.count;
        NSInteger take = (total < RS_FRESH_LIMIT) ? total : RS_FRESH_LIMIT;
        for (NSInteger i = total - 1; i >= total - take; i--) {
            id app = [all objectAtIndex:(NSUInteger)i];
            if ([app isKindOfClass:[NSDictionary class]]) [rev addObject:app];
        }
        return rev;
    }

    if (fresh.count > RS_FRESH_LIMIT) {
        fresh = [fresh objectsAtIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0, RS_FRESH_LIMIT)]];
    }
    return fresh;
}

- (void)refresh {
    RSDataStore *store = [RSDataStore sharedStore];

    [self stopAutoTimer];

    // Слайдер показывает свежие добавленные приложения, а не статичный набор
    [_featured release];
    _featured = [[self freshApps] retain];

    [_list release];
    _list = [[store allApps] retain];

    // При открытом поиске надпись «Загрузка каталога…» не показываем —
    // её состояние управляется только из refilter
    if (!_searching) {
        _empty.text = RSSTR(@"Загрузка каталога…", @"Loading catalog…");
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

        // Иконка справа: занимает по вертикали 40..112, по горизонтали w-92..w-20
        UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(w - 92, 40, 72, 72)];
        icon.layer.cornerRadius = [RSTheme isModern] ? 17.0 : 14.0;
        icon.clipsToBounds = YES;
        icon.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.25];
        [self loadImage:[app objectForKey:@"icon"] intoView:icon];
        [slide addSubview:icon];
        [icon release];

        // Текстовая колонка — до иконки: 16..w-104. Всё текстовое живёт в ней,
        // чтобы описание не наезжало на иконку и кнопку
        CGFloat textW = w - 120;

        // Название: две строки с переносом по словам — длинные имена
        // («Assassin's Creed Identity») больше не режутся в слайде.
        // Короткие остаются одной строкой, вид не меняется
        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(16, 30, textW, 44)];
        name.text = [app objectForKey:@"name"];
        name.font = [UIFont boldSystemFontOfSize:19];
        name.numberOfLines = 2;
        name.lineBreakMode = NSLineBreakByWordWrapping;
        name.textColor = [UIColor whiteColor];
        name.backgroundColor = [UIColor clearColor];
        [slide addSubview:name];
        [name release];

        // Мета сдвинута ниже: название занимает место до 74
        UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(16, 76, textW, 18)];
        sub.text = [NSString stringWithFormat:@"%@ · %@",
                    RSDisplayCategory([app objectForKey:@"category"]),
                    RSDisplaySize([app objectForKey:@"size"])];
        sub.font = [UIFont systemFontOfSize:13];
        sub.textColor = [UIColor colorWithWhite:0.9 alpha:1.0];
        sub.backgroundColor = [UIColor clearColor];
        [slide addSubview:sub];
        [sub release];

        // Описание: ровно 2 строки внутри текстовой колонки (96..130).
        // Не наезжает ни на иконку (40..112, но правее), ни на кнопку
        NSString *descText = [app objectForKey:@"desc"];
        if (descText && descText.length > 0) {
            UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, 96, textW, 34)];
            desc.text = descText;
            desc.font = [UIFont systemFontOfSize:12];
            desc.textColor = [UIColor colorWithWhite:0.85 alpha:1.0];
            desc.backgroundColor = [UIColor clearColor];
            desc.numberOfLines = 2;
            desc.lineBreakMode = NSLineBreakByTruncatingTail;
            [slide addSubview:desc];
            [desc release];
        }

        // Кнопка «Установить» — под иконкой: иконка занимает y 40..112,
        // кнопка сразу под ней (126..156), вне текстовой колонки.
        // Тег 1000 + индекс слайда, по нему в sliderDownload: находим
        // запись приложения. ВАЖНО: тип Custom, а не RoundedRect —
        // на iOS 6 системная «стеклянная» кнопка рисует свой белый фон
        // и прячет белый текст.
        UIButton *dl = [UIButton buttonWithType:UIButtonTypeCustom];
        dl.frame = CGRectMake(w - 104, 126, 92, 30);
        [dl setTitle:RSSTR(@"Установить", @"Install") forState:UIControlStateNormal];
        dl.titleLabel.font = [UIFont boldSystemFontOfSize:13];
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

    [self startAutoTimer];
}

// Тап-жест не должен начинаться на UIButton — иначе кнопка «Установить»
// никогда не получит своё нажатие
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldReceiveTouch:(UITouch *)touch {
    return ![touch.view isKindOfClass:[UIButton class]];
}

- (void)sliderDownload:(UIButton *)btn {
    NSInteger i = btn.tag - 1000;
    if (i < 0 || i >= (NSInteger)_featured.count) return;
    NSDictionary *app = [_featured objectAtIndex:i];

    [self stopAutoTimer];

    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];

    [self startAutoTimer];
}

- (void)autoScroll {
    if (_searching) return;
    if (_featured.count < 2) return;
    NSInteger next = (_dots.currentPage + 1) % (int)_featured.count;
    [_slider scrollRectToVisible:CGRectMake(self.view.bounds.size.width * next, 0, self.view.bounds.size.width, 180) animated:YES];
    _dots.currentPage = next;
}

- (void)sliderTapped:(UITapGestureRecognizer *)tap {
    // Сброс таймера при тапе: автопрокрутка не мешает пользователю,
    // перезапустим её заново после открытия деталей
    [self stopAutoTimer];

    CGPoint p = [tap locationInView:_slider];
    NSInteger page = floor(p.x / self.view.bounds.size.width);
    if (page < 0 || page >= (NSInteger)_featured.count) return;
    NSDictionary *app = [_featured objectAtIndex:page];
    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];

    [self startAutoTimer];
}

#pragma mark - Прокрутка слайдера вручную

// Пока пользователь листает пальцем, автопрокрутка стоит на паузе —
// иначе таймер срывал свайп и листал слайды «поверх» руки.
// Возобновляем только когда прокрутка полностью успокоилась

- (void)scrollViewWillBeginDragging:(UIScrollView *)sv {
    if (sv == _slider) [self stopAutoTimer];
}

- (void)scrollViewDidEndDragging:(UIScrollView *)sv willDecelerate:(BOOL)decelerate {
    if (sv == _slider && !decelerate) [self startAutoTimer];
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)sv {
    if (sv != _slider) return;

    // После ручного флика пересчитываем текущую страницу по факту,
    // иначе точка на UIPageControl отставала на один слайд
    CGFloat w = self.view.bounds.size.width;
    NSInteger page = (NSInteger)floor((_slider.contentOffset.x + w / 2.0) / w);
    if (page < 0) page = 0;
    if (page >= (NSInteger)_featured.count) page = (NSInteger)_featured.count - 1;
    _dots.currentPage = page;

    [self startAutoTimer];
}

// Анимированная автопрокрутка тоже заканчивается здесь — стартуем
// следующий отсчёт только после того, как анимация дошла до слайда
- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)sv {
    if (sv == _slider) [self startAutoTimer];
}

#pragma mark - Загрузка иконок без гонки

// Ключ — NSValue вокруг view, проверка URL при возврате:
// при reuse ячейка не получит чужую иконку
- (void)loadImage:(NSString *)urlString intoView:(UIImageView *)view {
    view.image = nil;
    if (!urlString || urlString.length < 5) return;

    NSValue *key = [NSValue valueWithNonretainedObject:view];
    [_pendingIcons setObject:urlString forKey:key];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        UIImage *img = RSImageForIcon(urlString);
        if (!img) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *want = [_pendingIcons objectForKey:key];
            if (!want || ![want isEqualToString:urlString]) return;
            [_pendingIcons removeObjectForKey:key];
            view.image = img;
        });
    });
}

#pragma mark - Поиск

- (void)openSearch {
    _searching = YES;
    _search.text = @"";
    _table.tableHeaderView = _searchHeader;
    [_search becomeFirstResponder];
    [self refilter];
}

- (void)closeSearch {
    _searching = NO;
    _search.text = @"";
    _table.tableHeaderView = _header;
    _empty.text = RSSTR(@"Загрузка каталога…", @"Loading catalog…");
    _empty.hidden = _list.count > 0;
    [_table reloadData];
    [self startAutoTimer];
}

- (void)refilter {
    NSString *q = [_search.text lowercaseString];

    [_filtered removeAllObjects];
    if (q.length > 0) {
        for (NSDictionary *app in _list) {
            NSString *name = [app objectForKey:@"name"];
            NSString *cat = [app objectForKey:@"category"];
            NSString *desc = [app objectForKey:@"desc"];
            if ((name && [[name lowercaseString] rangeOfString:q].location != NSNotFound) ||
                (cat && [[cat lowercaseString] rangeOfString:q].location != NSNotFound) ||
                (desc && [[desc lowercaseString] rangeOfString:q].location != NSNotFound)) {
                [_filtered addObject:app];
            }
        }
    }

    if (_searching) {
        if (_filtered.count == 0) {
            // Пустая строка поиска — это не «ничего не найдено»,
            // пользователь просто ещё не начал печатать
            _empty.text = (q.length > 0) ? RSSTR(@"Ничего не найдено", @"Nothing found") : @"";
            _empty.hidden = (q.length == 0);
        } else {
            _empty.hidden = YES;
        }
    }
    [_table reloadData];
}

- (void)searchBar:(UISearchBar *)sb textDidChange:(NSString *)searchText {
    [self refilter];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)sb {
    [sb resignFirstResponder];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)sb {
    [sb resignFirstResponder];
    [self closeSearch];
}

#pragma mark - Таблица

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _searching ? _filtered.count : _list.count;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 76.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"AppCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;

        // На iOS 6 cell.backgroundColor у plain-ячеек не работает —
        // только явный backgroundView
        UIView *bg = [[UIView alloc] initWithFrame:cell.bounds];
        bg.backgroundColor = [UIColor whiteColor];
        bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        cell.backgroundView = bg;
        [bg release];
        cell.backgroundColor = [UIColor clearColor];

        UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(12, 12, 52, 52)];
        icon.tag = 1;
        icon.layer.cornerRadius = 11.0;
        icon.clipsToBounds = YES;
        icon.backgroundColor = [UIColor colorWithWhite:0.88 alpha:1.0];
        [cell.contentView addSubview:icon];
        [icon release];

        // Название: две строки (10..44) и на всю ширину справа от иконки —
        // раньше колонка была всего 150 px и длинные имена резались.
        // Перенос по словам, шрифт чуть компактнее, чтобы вторая строка
        // уместилась в высоту ячейки
        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(76, 10, 232, 34)];
        name.tag = 2;
        name.font = [UIFont boldSystemFontOfSize:15];
        name.numberOfLines = 2;
        name.lineBreakMode = NSLineBreakByWordWrapping;
        name.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:name];
        [name release];

        // Мета и категория сдвинуты ниже под двухстрочное название
        UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(76, 46, 232, 14)];
        meta.tag = 3;
        meta.font = [UIFont systemFontOfSize:12];
        meta.textColor = [UIColor grayColor];
        meta.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:meta];
        [meta release];

        UILabel *cat = [[UILabel alloc] initWithFrame:CGRectMake(76, 60, 232, 14)];
        cat.tag = 4;
        cat.font = [UIFont systemFontOfSize:12];
        cat.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:cat];
        [cat release];
    }

    NSDictionary *app = _searching ? [_filtered objectAtIndex:ip.row] : [_list objectAtIndex:ip.row];

    UIImageView *icon = (UIImageView *)[cell.contentView viewWithTag:1];
    UILabel *name = (UILabel *)[cell.contentView viewWithTag:2];
    UILabel *meta = (UILabel *)[cell.contentView viewWithTag:3];
    UILabel *cat = (UILabel *)[cell.contentView viewWithTag:4];

    name.text = [app objectForKey:@"name"];
    name.textColor = [RSTheme primaryText];
    meta.text = [NSString stringWithFormat:@"%@ · %@",
                 RSDisplayCategory([app objectForKey:@"category"]),
                 RSDisplaySize([app objectForKey:@"size"])];
    cat.text = RSDisplayCategory([app objectForKey:@"category"]);
    cat.textColor = [RSTheme accentColor];

    // Готовим ячейку к новому приложению: сбрасываем старую иконку
    // и грузим заново. Без этого переиспользованная ячейка носит
    // иконку предыдущего приложения. Сетка _pendingIcons в loadImage
    // не даст картинкам перепутаться при быстрых прокрутках,
    // а RSImageCache отдаёт повторные иконки из памяти.
    [self loadImage:[app objectForKey:@"icon"] intoView:icon];

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    NSDictionary *app = _searching ? [_filtered objectAtIndex:ip.row] : [_list objectAtIndex:ip.row];
    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];
}

@end
