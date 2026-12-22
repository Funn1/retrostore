#import "RSThemePickerVC.h"
#import "RSTheme.h"
#import "RSLang.h"

@implementation RSThemePickerVC

- (id)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        self.title = RSSTR(@"Темы", @"Themes");
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundView = nil;
    self.tableView.backgroundColor = [RSTheme pageBackground];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];
}

- (void)themeChanged:(NSNotification *)n {
    self.tableView.backgroundColor = [RSTheme pageBackground];
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return 4;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"ThemeCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.textLabel.font = [UIFont systemFontOfSize:17];
    }

    switch (ip.row) {
        case 0: cell.textLabel.text = RSSTR(@"Классика (iOS 6)", @"Classic (iOS 6)"); break;
        case 1: cell.textLabel.text = RSSTR(@"Flat голубой", @"Flat blue");          break;
        case 2: cell.textLabel.text = RSSTR(@"Flat мятный", @"Flat mint");           break;
        default:cell.textLabel.text = RSSTR(@"Flat красный", @"Flat red");           break;
    }
    cell.textLabel.textColor = [RSTheme primaryText];

    NSString *theme = [RSTheme themeName];
    BOOL selected =
        (ip.row == 0 && [theme isEqualToString:@"classic"]) ||
        (ip.row == 1 && [theme isEqualToString:@"flat_blue"]) ||
        (ip.row == 2 && [theme isEqualToString:@"flat_mint"]) ||
        (ip.row == 3 && [theme isEqualToString:@"flat_red"]);
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark
                                  : UITableViewCellAccessoryNone;

    // tintColor у UITableViewCell появился только в iOS 7 — проверяем селектор
    if ([cell respondsToSelector:@selector(setTintColor:)]) {
        cell.tintColor = [RSTheme isModern] ? [RSTheme accentColor]
                                            : [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    }
    cell.backgroundColor = [RSTheme cellBackground];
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
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [super dealloc];
}

@end
