#import "RSThemePickerVC.h"
#import "RSTheme.h"

@implementation RSThemePickerVC

- (id)init {
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        self.title = @"Выбор темы";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundView = nil;
    self.tableView.backgroundColor = [RSTheme pageBackground];
    self.tableView.separatorColor = [RSTheme secondaryText];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return 2;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 52.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"ThemeCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:id_];
        cell.accessoryType = UITableViewCellAccessoryNone;

        UIView *swatch = [[UIView alloc] initWithFrame:CGRectMake(14, 12, 28, 28)];
        swatch.tag = 21;
        swatch.layer.cornerRadius = 6.0;
        swatch.clipsToBounds = YES;
        [cell.contentView addSubview:swatch];
        [swatch release];
    }

    cell.textLabel.frame = CGRectMake(56, 10, 220, 22);
    cell.detailTextLabel.frame = CGRectMake(56, 30, 220, 16);

    BOOL modern = [RSTheme isModern];
    BOOL selected = (ip.row == (modern ? 1 : 0));

    if (ip.row == 0) {
        cell.textLabel.text = @"Классика iOS 6";
        cell.detailTextLabel.text = @"Градиенты и сталь iOS 6";
        ((UIView *)[cell viewWithTag:21]).backgroundColor =
            [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    } else {
        cell.textLabel.text = @"Плоский голубой";
        cell.detailTextLabel.text = @"Плоский, акцент синий";
        ((UIView *)[cell viewWithTag:21]).backgroundColor = [RSTheme accentColor];
    }

    cell.textLabel.textColor = [RSTheme primaryText];
    cell.detailTextLabel.textColor = [RSTheme secondaryText];
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark
                                  : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    BOOL newModern = (ip.row == 1);
    if (newModern == [RSTheme isModern]) return;

    [RSTheme setModern:newModern];
    [RSTheme applyAppearance];
    [[NSNotificationCenter defaultCenter] postNotificationName:RSThemeChangedNotification
                                                        object:nil];
    [tv reloadData];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.7 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        [self.navigationController popViewControllerAnimated:YES];
    });
}

@end
