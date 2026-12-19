#import "RSThemeSettingsVC.h"
#import "RSTheme.h"
#import "RSThemePickerVC.h"

// Экран «Настройки»: список пунктов настроек
@interface RSThemeSettingsVC () <UITableViewDelegate, UITableViewDataSource>
@end

@implementation RSThemeSettingsVC {
    UITableView *_table;
}

- (id)init {
    self = [super init];
    if (self) {
        self.title = @"Настройки";
    }
    return self;
}

- (void)dealloc {
    [_table release];
    [super dealloc];
}

- (void)loadView {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.backgroundColor = [RSTheme pageBackground];
    self.view = v;
    [v release];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _table.delegate = self;
    _table.dataSource = self;
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundColor = [RSTheme pageBackground];
    [self.view addSubview:_table];
    [_table release];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    // Обновляем строку «Тема оформления», если тему поменяли в глубине
    self.view.backgroundColor = [RSTheme pageBackground];
    _table.backgroundColor = [RSTheme pageBackground];
    [_table reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv {
    return 1;
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return @"Темы";
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return 1;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 48.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"SetCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:id_];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }

    cell.backgroundColor = [UIColor whiteColor];
    cell.textLabel.font = [UIFont systemFontOfSize:17];
    cell.textLabel.textColor = [RSTheme primaryText];
    cell.textLabel.text = @"Тема оформления";

    // Справа — название активной темы, чтобы было видно без захода внутрь
    cell.detailTextLabel.font = [UIFont systemFontOfSize:15];
    cell.detailTextLabel.textColor = [RSTheme accentColor];
    cell.detailTextLabel.text = [RSTheme isModern] ? @"iOS 27" : @"iOS 6";

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    RSThemePickerVC *picker = [[RSThemePickerVC alloc] init];
    [self.navigationController pushViewController:picker animated:YES];
    [picker release];
}

@end
