#import "RSAppListVC.h"
#import "RSAppDetailVC.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - Кэш картинок (общий для всех списков)

static NSMutableDictionary *RSImageCache = nil;

static UIImage *RSCachedImageForURL(NSString *urlString) {
    if (!urlString || urlString.length < 5) return nil;
    if (!RSImageCache) RSImageCache = [[NSMutableDictionary alloc] init];

    @synchronized (RSImageCache) {
        UIImage *cached = [RSImageCache objectForKey:urlString];
        if (cached) return cached;
    }

    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return nil;
    NSData *data = [NSData dataWithContentsOfURL:url];
    if (!data) return nil;
    UIImage *img = [UIImage imageWithData:data];
    if (img) {
        @synchronized (RSImageCache) {
            [RSImageCache setObject:img forKey:urlString];
        }
    }
    return img;
}

#pragma mark - Список приложений категории

@implementation RSAppListVC {
    NSString *_listTitle;
    NSArray *_apps;
    UITableView *_table;
    NSMutableDictionary *_rowURLs; // какой URL ждёт каждая строка
}

- (id)initWithTitle:(NSString *)title apps:(NSArray *)apps {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _listTitle = [title retain];
        _apps = [apps retain];
        self.title = title;
    }
    return self;
}

- (void)dealloc {
    [_listTitle release];
    [_apps release];
    [_table release];
    [_rowURLs release];
    [super dealloc];
}

- (void)loadView {
    _table = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)
                                          style:UITableViewStylePlain];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.dataSource = self;
    _table.delegate = self;
    _table.backgroundColor = [UIColor whiteColor];
    self.view = _table;
    [_table release];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [_rowURLs release];
    _rowURLs = [[NSMutableDictionary alloc] init];

    if (_apps.count == 0) {
        UILabel *empty = [[UILabel alloc] initWithFrame:CGRectMake(16, 100, 288, 60)];
        empty.text = @"Здесь пока пусто";
        empty.font = [UIFont systemFontOfSize:15];
        empty.textColor = [UIColor colorWithWhite:0.5 alpha:1.0];
        empty.textAlignment = UITextAlignmentCenter;
        empty.backgroundColor = [UIColor clearColor];
        self.tableView = nil; // не используем — просто фон
        [_table addSubview:empty];
        [empty release];
    }
}

#pragma mark - Таблица

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)_apps.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 72;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellID = @"RSAppCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellID];
    if (!cell) {
        cell = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                       reuseIdentifier:CellID] autorelease];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(12, 9, 54, 54)];
        icon.tag = 101;
        icon.layer.cornerRadius = 12.0;
        icon.clipsToBounds = YES;
        icon.backgroundColor = [UIColor colorWithWhite:0.90 alpha:1.0];
        [cell.contentView addSubview:icon];
        [icon release];

        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(78, 14, 320 - 78 - 30, 22)];
        name.tag = 102;
        name.font = [UIFont boldSystemFontOfSize:17];
        name.textColor = [UIColor colorWithWhite:0.15 alpha:1.0];
        name.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:name];
        [name release];

        UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(78, 40, 320 - 78 - 30, 18)];
        meta.tag = 103;
        meta.font = [UIFont systemFontOfSize:13];
        meta.textColor = [UIColor colorWithWhite:0.45 alpha:1.0];
        meta.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:meta];
        [meta release];
    }

    NSDictionary *app = [_apps objectAtIndex:indexPath.row];

    UILabel *nameLabel = (UILabel *)[cell.contentView viewWithTag:102];
    nameLabel.text = [app objectForKey:@"name"];

    UILabel *metaLabel = (UILabel *)[cell.contentView viewWithTag:103];
    metaLabel.text = [NSString stringWithFormat:@"%@ · %@",
                      [app objectForKey:@"version"], [app objectForKey:@"size"]];

    UIImageView *iconView = (UIImageView *)[cell.contentView viewWithTag:101];
    iconView.image = nil;

    [self loadIcon:[app objectForKey:@"icon"] forRow:indexPath.row];
    return cell;
}

// Качаем иконку в фоне; при возврате проверяем, что строка всё ещё ждёт именно этот URL —
// иначе при быстрой прокрутке картинка уедет не в свою ячейку
- (void)loadIcon:(NSString *)urlString forRow:(NSUInteger)row {
    if (!urlString || urlString.length < 5) return;
    [_rowURLs setObject:urlString forKey:[NSNumber numberWithUnsignedInteger:row]];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        UIImage *img = RSCachedImageForURL(urlString);
        if (!img) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSNumber *want = [_rowURLs objectForKey:[NSNumber numberWithUnsignedInteger:row]];
            if (!want || ![want isEqualToString:urlString]) return;
            NSIndexPath *ip = [NSIndexPath indexPathForRow:row inSection:0];
            UITableViewCell *cell = [_table cellForRowAtIndexPath:ip];
            if (!cell) return;
            UIImageView *iv = (UIImageView *)[cell.contentView viewWithTag:101];
            iv.image = img;
        });
    });
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *app = [_apps objectAtIndex:indexPath.row];
    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];
}

@end
