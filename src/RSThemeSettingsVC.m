#import "RSThemeSettingsVC.h"
#import "RSTheme.h"

@implementation RSThemeSettingsVC

- (id)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Настройки";
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv {
    return 1;
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return @"Тема оформления";
}

- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    return @"Тема применяется сразу, перезапуск не нужен.";
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return [RSTheme themeCount];
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 50.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"ThemeCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.selectionStyle = UITableViewCellSelectionStyleGray;

        // Цветной образец темы
        UIView *swatch = [[UIView alloc] initWithFrame:CGRectMake(16, 11, 28, 28)];
        swatch.tag = 10;
        swatch.layer.cornerRadius = 7.0;
        swatch.layer.masksToBounds = YES;
        swatch.layer.borderColor = [[UIColor colorWithWhite:0.78 alpha:1.0] CGColor];
        swatch.layer.borderWidth = 1.0;
        [cell.contentView addSubview:swatch];
        [swatch release];
    }

    cell.backgroundColor = [UIColor whiteColor];
    cell.textLabel.font = [UIFont systemFontOfSize:17];
    cell.textLabel.textColor = [RSTheme primaryText];
    cell.textLabel.text = [RSTheme themeNameAtIndex:ip.row];

    UIView *swatch = (UIView *)[cell viewWithTag:10];
    swatch.backgroundColor = [RSTheme accentColorAtIndex:ip.row];

    cell.accessoryType = ([RSTheme current] == ip.row)
        ? UITableViewCellAccessoryCheckmark
        : UITableViewCellAccessoryNone;

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if ([RSTheme current] == ip.row) return;

    [RSTheme setCurrent:ip.row];
    [RSTheme applyAppearance];
    [[NSNotificationCenter defaultCenter] postNotificationName:RSThemeChangedNotification object:nil];
    [tv reloadData];
}

- (void)dealloc {
    [super dealloc];
}

@end
