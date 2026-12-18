#import "RSCategoriesVC.h"
#import "RSDataStore.h"
#import "RSAppListVC.h"

@implementation RSCategoriesVC {
    UITableView *_table;
    NSArray *_cats;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];

    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _table.delegate = self;
    _table.dataSource = self;
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_table];
    [_table release];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updated:)
                                                 name:RSCatalogUpdatedNotification
                                               object:nil];
    [self refresh];
}

- (void)updated:(NSNotification *)n {
    [self refresh];
}

- (void)refresh {
    [_cats release];
    _cats = [[[RSDataStore sharedStore] categoryNames] retain];
    [_table reloadData];
}

- (NSString *)emojiForCategory:(NSString *)cat {
    if ([cat isEqualToString:@"Игры"])        return @"🎮";
    if ([cat isEqualToString:@"Приложения"])  return @"📱";
    if ([cat isEqualToString:@"Утилиты"])     return @"🔧";
    if ([cat isEqualToString:@"Твики"])       return @"⚙️";
    if ([cat isEqualToString:@"Обои"])        return @"🌄";
    return @"❓";
}

- (UIColor *)colorForCategory:(NSString *)cat {
    if ([cat isEqualToString:@"Игры"])        return [UIColor colorWithRed:0.91 green:0.30 blue:0.24 alpha:1.0];
    if ([cat isEqualToString:@"Приложения"])  return [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    if ([cat isEqualToString:@"Утилиты"])     return [UIColor colorWithRed:0.95 green:0.60 blue:0.10 alpha:1.0];
    if ([cat isEqualToString:@"Твики"])       return [UIColor colorWithRed:0.55 green:0.35 blue:0.75 alpha:1.0];
    if ([cat isEqualToString:@"Обои"])        return [UIColor colorWithRed:0.10 green:0.62 blue:0.55 alpha:1.0];
    return [UIColor grayColor];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _cats.count;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 60.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"CatCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:id_];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        UIImageView *badge = [[UIImageView alloc] initWithFrame:CGRectMake(14, 14, 32, 32)];
        badge.tag = 9;
        badge.layer.cornerRadius = 8.0;
        badge.clipsToBounds = YES;
        [cell.contentView addSubview:badge];
        [badge release];

        UILabel *letter = [[UILabel alloc] initWithFrame:CGRectMake(14, 12, 32, 32)];
        letter.tag = 10;
        letter.textAlignment = NSTextAlignmentCenter;
        letter.textColor = [UIColor whiteColor];
        letter.font = [UIFont systemFontOfSize:18];
        letter.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:letter];
        [letter release];

        UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(58, 18, 160, 24)];
        title.tag = 11;
        title.font = [UIFont boldSystemFontOfSize:17];
        title.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:title];
        [title release];
    }

    NSString *cat = [_cats objectAtIndex:ip.row];

    UIImageView *badge = (UIImageView *)[cell viewWithTag:9];
    badge.backgroundColor = [self colorForCategory:cat];

    UILabel *letter = (UILabel *)[cell viewWithTag:10];
    letter.text = [self emojiForCategory:cat];

    UILabel *title = (UILabel *)[cell viewWithTag:11];
    title.text = cat;

    cell.detailTextLabel.text = [NSString stringWithFormat:@"%d", (int)[[RSDataStore sharedStore] appsForCategory:cat].count];
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    RSAppListVC *list = [[RSAppListVC alloc] initWithCategory:[_cats objectAtIndex:ip.row]];
    [self.navigationController pushViewController:list animated:YES];
    [list release];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_cats release];
    [super dealloc];
}

@end
