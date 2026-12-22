#import "RSThemeSettingsVC.h"
#import "RSThemePickerVC.h"
#import "RSLanguageVC.h"
#import "RSLang.h"
#import "RSTheme.h"

@implementation RSThemeSettingsVC {
    NSArray *_titles;
}

- (id)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        self.title = RSSTR(@"Настройки", @"Settings");
    }
    return self;
}

- (void)dealloc {
    [_titles release];
    [super dealloc];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundView = nil;
    self.tableView.backgroundColor = [RSTheme pageBackground];

    _titles = [[NSArray arrayWithObjects:
                RSSTR(@"Темы", @"Themes"),
                RSSTR(@"Язык", @"Language"), nil] retain];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    // Пересобираем при возврате: заголовки могут смениться, если
    // пользователь переключил язык в RSLanguageVC
    [_titles release];
    _titles = [[NSArray arrayWithObjects:
                RSSTR(@"Темы", @"Themes"),
                RSSTR(@"Язык", @"Language"), nil] retain];
    self.title = RSSTR(@"Настройки", @"Settings");
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _titles.count;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"SettingsCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.textLabel.font = [UIFont systemFontOfSize:17];
    }

    cell.textLabel.text = [_titles objectAtIndex:ip.row];
    cell.textLabel.textColor = [RSTheme primaryText];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.backgroundColor = [RSTheme cellBackground];
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    UIViewController *vc = nil;
    if (ip.row == 0) {
        vc = [[RSThemePickerVC alloc] init];
    } else {
        vc = [[RSLanguageVC alloc] init];
    }
    [self.navigationController pushViewController:vc animated:YES];
    [vc release];
}

@end
