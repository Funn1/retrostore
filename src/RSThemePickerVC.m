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
    return 4;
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

    NSString *theme = [RSTheme themeName];
    BOOL selected =
        (ip.row == 0 && [theme isEqualToString:@"classic"]) ||
        (ip.row == 1 && [theme isEqualToString:@"flat_blue"]) ||
        (ip.row == 2 && [theme isEqualToString:@"flat_mint"]) ||
        (ip.row == 3 && [theme isEqualToString:@"flat_red"]);

    if (ip.row == 0) {
        cell.textLabel.text = @"Классика iOS 6";
        cell.detailTextLabel.text = @"Градиенты и сталь iOS 6";
        ((UIView *)[cell viewWithTag:21]).backgroundColor =
            [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    } else if (ip.row == 1) {
        cell.textLabel.text = @"Плоский голубой";
        cell.detailTextLabel.text = @"Плоский, акцент синий";
        ((UIView *)[cell viewWithTag:21]).backgroundColor = [RSTheme accentColor];
    } else if (ip.row == 2) {
        cell.textLabel.text = @"Плоский мятный";
        cell.detailTextLabel.text = @"Плоский, акцент мятный";
        ((UIView *)[cell viewWithTag:21]).backgroundColor =
            [UIColor colorWithRed:0.10 green:0.66 blue:0.55 alpha:1.0];
    } else {
        cell.textLabel.text = @"Плоский красный";
        cell.detailTextLabel.text = @"Плоский, акцент красный";
        ((UIView *)[cell viewWithTag:21]).backgroundColor =
            [UIColor colorWithRed:0.86 green:0.22 blue:0.19 alpha:1.0];
    }

    cell.textLabel.textColor = [RSTheme primaryText];
    cell.detailTextLabel.textColor = [RSTheme secondaryText];
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark
                                  : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    NSString *newTheme = nil;
    switch (ip.row) {
        case 0: newTheme = @"classic";   break;
        case 1: newTheme = @"flat_blue"; break;
        case 2: newTheme = @"flat_mint"; break;
        default:newTheme = @"flat_red";  break;
    }
    if ([newTheme isEqualToString:[RSTheme themeName]]) return;

    [RSTheme setThemeName:newTheme];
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
