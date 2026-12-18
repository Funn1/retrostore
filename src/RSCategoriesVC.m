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
    _cats = [[[RSDataStore sharedStore] categories] retain];
    [_table reloadData];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _cats.count;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 52.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"CatCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:id_];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.textLabel.font = [UIFont boldSystemFontOfSize:17];
        cell.textLabel.frame = CGRectMake(52, 16, 180, 22);

        UIImageView *badge = [[UIImageView alloc] initWithFrame:CGRectMake(14, 14, 24, 24)];
        badge.tag = 9;
        badge.backgroundColor = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
        badge.layer.cornerRadius = 6.0;
        badge.clipsToBounds = YES;
        [cell.contentView addSubview:badge];
        [badge release];

        UILabel *letter = [[UILabel alloc] initWithFrame:CGRectMake(14, 12, 24, 24)];
        letter.tag = 10;
        letter.textAlignment = NSTextAlignmentCenter;
        letter.textColor = [UIColor whiteColor];
        letter.font = [UIFont boldSystemFontOfSize:14];
        letter.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:letter];
        [letter release];
    }

    NSString *cat = [_cats objectAtIndex:ip.row];
    cell.textLabel.text = cat;
    UILabel *letter = (UILabel *)[cell viewWithTag:10];
    letter.text = cat.length > 0 ? [[cat substringToIndex:1] uppercaseString] : @"?";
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
