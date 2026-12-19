#import "RSHomeVC.h"
#import "RSDataStore.h"
#import "RSAppDetailVC.h"
#import "RSTheme.h"

#pragma mark - Кэш картинок (общий для всех списков)

static NSMutableDictionary *RSHomeImageCache = nil;

static UIImage *RSHomeCachedImage(NSString *urlString) {
    if (!urlString || urlString.length < 5) return nil;
    if (!RSHomeImageCache) RSHomeImageCache = [[NSMutableDictionary alloc] init];

    @synchronized (RSHomeImageCache) {
        UIImage *cached = [RSHomeImageCache objectForKey:urlString];
        if (cached) return cached;
    }

    NSData *data = [NSData dataWithContentsOfURL:[NSURL URLWithString:urlString]];
    UIImage *img = [UIImage imageWithData:data];
    if (img) {
        @synchronized (RSHomeImageCache) {
            [RSHomeImageCache setObject:img forKey:urlString];
        }
    }
    return img;
}

#pragma mark - Иконки шапки: лупа и три точки, два стиля

static UIImage *RSDrawSearchIcon(UIColor *color, BOOL flat) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(24, 24), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();

    if (flat) {
        // Flat: тонкая контурная лупа
        CGContextSetStrokeColorWithColor(c, color.CGColor);
        CGContextSetLineWidth(c, 2.4);
        CGContextSetLineCap(c, kCGLineCapRound);
        CGContextAddEllipseInRect(c, CGRectMake(4, 4, 12, 12));
        CGContextStrokePath(c);
        CGContextMoveToPoint(c, 15.0, 15.0);
        CGContextAddLineToPoint(c, 21.0, 21.0);
        CGContextStrokePath(c);
    } else {
        // Классика: плотная заливка, как системные иконки iOS 6
        CGContextSetFillColorWithColor(c, color.CGColor);
        CGContextFillEllipseInRect(c, CGRectMake(4, 4, 12, 12));
        CGContextSetStrokeColorWithColor(c, color.CGColor);
        CGContextSetLineWidth(c, 4.0);
        CGContextSetLineCap(c, kCGLineCapRound);
        CGContextMoveToPoint(c, 15.0, 15.0);
        CGContextAddLineToPoint(c, 21.0, 21.0);
        CGContextStrokePath(c);
    }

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

@interface RSHomeVC () <UISearchBarDelegate, UIScrollViewDelegate, UITableViewDataSource, UITableViewDelegate>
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
    _table.backgroundColor = [RSTheme pageBackground];
    [self.view addSubview:_table];
    [_table release];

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
    [_slider addGestureRecognizer:tap];
    [tap release];

    // Шапка поиска: строка с кнопкой «Отмена»
    _searchHeader = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    _searchHeader.backgroundColor = [RSTheme pageBackground];

    _search = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    _search.placeholder = @"Поиск приложений";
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
    [_empty release];

    [self updateBarButtons];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(catalogUpdated:)
                                                 name:RSCatalogUpdatedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];
    [self refresh];
}

// Кнопки шапки пересоздаются в стиле активной темы — вызывается и на старте, и на смене темы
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

- (void)refresh {
    RSDataStore *store = [RSDataStore sharedStore];

    [_timer invalidate];
    [_timer release];
    _timer = nil;

    [_featured release];
    _featured = [[store featuredApps] retain];

    [_list release];
    _list = [[store allApps] retain];

    if (!_searching) {
        _empty.text = @"Загрузка каталога…";
        _empty.hidden = _list.count > 0;
    }

    CGFloat w = self.view.bounds.size.width;
    _header.frame = CGRectMake(0, 0, w, 210);
    _slider.frame = CGRectMake(0, 0, w, 180);
    _dots.frame = CGRectMake(0, 182, w, 20);
    _slider.contentSize = CGSizeMake(w * _featured.count, 180);
    for (UIView *v in [_slider subviews]) [v removeFromSuperview];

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

        // Описание приложения (до 4 строк, длинное — с многоточием)
        NSString *descText = [app objectForKey:@"desc"];
        if (descText && descText.length > 0) {
            UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, 86, w - 120, 74)];
            desc.text = descText;
            desc.font = [UIFont systemFontOfSize:12];
            desc.textColor = [UIColor colorWithWhite:0.85 alpha:1.0];
            desc.backgroundColor = [UIColor clearColor];
            desc.numberOfLines = 4;
            desc.lineBreakMode = NSLineBreakByTruncatingTail;
            [slide addSubview:desc];
            [desc release];
        }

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

- (void)autoScroll {
    if (_searching) return;
    if (_featured.count < 2) return;
    NSInteger next = (_dots.currentPage + 1) % (int)_featured.count;
    [_slider scrollRectToVisible:CGRectMake(self.view.bounds.size.width * next, 0, self.view.bounds.size.width, 180) animated:YES];
    _dots.currentPage = next;
}

- (void)sliderTapped:(UITapGestureRecognizer *)tap {
    CGPoint p = [tap locationInView:_slider];
    NSInteger page = floor(p.x / self.view.bounds.size.width);
    if (page < 0 || page >= (NSInteger)_featured.count) return;
    NSDictionary *app = [_featured objectAtIndex:page];
    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];
}

// Загрузка с кэшем и защитой: картинку получает только тот элемент,
// который всё ещё ждёт именно этот URL — при прокрутке ничего не перепутается
- (void)loadImage:(NSString *)urlString intoView:(UIImageView *)view {
    view.image = nil;
    if (!urlString || urlString.length < 5) return;

    NSValue *key = [NSValue valueWithNonretainedObject:view];
    [_pendingIcons setObject:urlString forKey:key];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        UIImage *img = RSHomeCachedImage(urlString);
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
    _empty.hidden = _list.count > 0;
    _empty.text = @"Загрузка каталога…";
    [_table reloadData];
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
            _empty.text = @"Ничего не найдено";
            _empty.hidden = NO;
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
        cell.backgroundColor = [UIColor clearColor];
        cell.backgroundView = nil;

        UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(12, 12, 52, 52)];
        icon.tag = 1;
        icon.layer.cornerRadius = 11.0;
        icon.clipsToBounds = YES;
        icon.backgroundColor = [UIColor colorWithWhite:0.88 alpha:1.0];
        [cell.contentView addSubview:icon];
        [icon release];

        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(76, 14, 150, 20)];
        name.tag = 2;
        name.font = [UIFont boldSystemFontOfSize:16];
        name.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:name];
        [name release];

        UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(76, 36, 150, 16)];
        meta.tag = 3;
        meta.font = [UIFont systemFontOfSize:12];
        meta.textColor = [UIColor grayColor];
        meta.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:meta];
        [meta release];

        UILabel *cat = [[UILabel alloc] initWithFrame:CGRectMake(76, 54, 150, 14)];
        cat.tag = 4;
        cat.font = [UIFont systemFontOfSize:12];
        cat.textColor = [RSTheme accentColor];
        cat.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:cat];
        [cat release];

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeRoundedRect];
        btn.frame = CGRectMake(cell.contentView.bounds.size.width - 92, 20, 80, 32);
        btn.tag = 5;
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
        [btn setTitleColor:[RSTheme accentColor] forState:UIControlStateNormal];
        [btn setTitle:@"ОТКРЫТЬ" forState:UIControlStateNormal];
        [cell.contentView addSubview:btn];
    }

    cell.backgroundColor = [UIColor clearColor];

    NSArray *src = _searching ? (NSArray *)_filtered : _list;
    NSDictionary *app = [src objectAtIndex:ip.row];
    UIImageView *icon = (UIImageView *)[cell viewWithTag:1];
    UILabel *name = (UILabel *)[cell viewWithTag:2];
    UILabel *meta = (UILabel *)[cell viewWithTag:3];
    UILabel *cat = (UILabel *)[cell viewWithTag:4];

    name.text = [app objectForKey:@"name"];
    name.textColor = [RSTheme primaryText];
    meta.text = [NSString stringWithFormat:@"%@ · %@", [app objectForKey:@"version"], [app objectForKey:@"size"]];
    meta.textColor = [RSTheme secondaryText];
    cat.text = [app objectForKey:@"category"];
    [self loadImage:[app objectForKey:@"icon"] intoView:icon];

    UIButton *btn = (UIButton *)[cell viewWithTag:5];
    [btn removeTarget:nil action:nil forControlEvents:UIControlEventAllEvents];
    btn.tag = 500 + ip.row;
    [btn addTarget:self action:@selector(openDetail:) forControlEvents:UIControlEventTouchUpInside];

    return cell;
}

- (void)openDetail:(UIButton *)btn {
    [_search resignFirstResponder];
    NSArray *src = _searching ? (NSArray *)_filtered : _list;
    NSDictionary *app = [src objectAtIndex:btn.tag - 500];
    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];
}

- (void)showAbout {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"RetroStore"
                                                    message:@"Автор: Funn1_4pda\nMail: funn68@gmail.com\nGitHub: retrostore\nСборка: 18"
                                                   delegate:nil
                                          cancelButtonTitle:@"Закрыть"
                                          otherButtonTitles:nil];
    [alert show];
    [alert release];
}

- (void)dealloc {
    [_timer invalidate];
    [_timer release];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_featured release];
    [_list release];
    [_filtered release];
    [_pendingIcons release];
    [_header release];
    [_searchHeader release];
    [super dealloc];
}

@end
