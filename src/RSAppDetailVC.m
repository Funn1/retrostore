#import "RSAppDetailVC.h"

@implementation RSAppDetailVC {
    NSDictionary *_app;
    UIScrollView *_scroll;
    UIButton *_installBtn;
}

- (id)initWithApp:(NSDictionary *)app {
    self = [super init];
    if (self) {
        _app = app;
        self.title = [app objectForKey:@"name"];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    CGFloat w = self.view.bounds.size.width;

    _scroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _scroll.contentSize = CGSizeMake(w, 560);
    [self.view addSubview:_scroll];

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(16, 16, 64, 64)];
    icon.layer.cornerRadius = 13.0;
    icon.clipsToBounds = YES;
    NSString *iconURL = [_app objectForKey:@"icon"];
    if (iconURL && iconURL.length > 5) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:iconURL]]];
            if (img) dispatch_async(dispatch_get_main_queue(), ^{ icon.image = img; });
        });
    }
    [_scroll addSubview:icon];

    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(92, 18, w - 108, 22)];
    name.text = [_app objectForKey:@"name"];
    name.font = [UIFont boldSystemFontOfSize:19];
    [_scroll addSubview:name];

    UILabel *cat = [[UILabel alloc] initWithFrame:CGRectMake(92, 42, w - 108, 16)];
    cat.text = [NSString stringWithFormat:@"%@ · %@", [_app objectForKey:@"category"], [_app objectForKey:@"version"]];
    cat.font = [UIFont systemFontOfSize:13];
    cat.textColor = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    [_scroll addSubview:cat];

    UILabel *size = [[UILabel alloc] initWithFrame:CGRectMake(92, 60, w - 108, 16)];
    size.text = [_app objectForKey:@"size"];
    size.font = [UIFont systemFontOfSize:12];
    size.textColor = [UIColor grayColor];
    [_scroll addSubview:size];

    _installBtn = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _installBtn.frame = CGRectMake(16, 100, 130, 34);
    _installBtn.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [_installBtn setTitle:@"УСТАНОВИТЬ" forState:UIControlStateNormal];
    [_installBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _installBtn.backgroundColor = [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    _installBtn.layer.cornerRadius = 8.0;
    [_installBtn addTarget:self action:@selector(installTapped) forControlEvents:UIControlEventTouchUpInside];
    [_scroll addSubview:_installBtn];

    UILabel *descTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 152, w - 32, 20)];
    descTitle.text = @"Описание";
    descTitle.font = [UIFont boldSystemFontOfSize:16];
    [_scroll addSubview:descTitle];

    UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, 176, w - 32, 120)];
    desc.text = [_app objectForKey:@"desc"];
    if (!desc.text || desc.text.length == 0) desc.text = @"Описание появится позже.";
    desc.font = [UIFont systemFontOfSize:14];
    desc.numberOfLines = 0;
    desc.lineBreakMode = NSLineBreakByWordWrapping;
    desc.textColor = [UIColor colorWithWhite:0.25 alpha:1.0];
    [_scroll addSubview:desc];

    UILabel *shotTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 306, w - 32, 20)];
    shotTitle.text = @"Скриншоты";
    shotTitle.font = [UIFont boldSystemFontOfSize:16];
    [_scroll addSubview:shotTitle];

    UIScrollView *shots = [[UIScrollView alloc] initWithFrame:CGRectMake(16, 330, w - 32, 220)];
    [_scroll addSubview:shots];

    NSArray *shotURLs = [_app objectForKey:@"screenshots"];
    CGFloat x = 0;
    for (NSString *sURL in shotURLs) {
        UIImageView *sv = [[UIImageView alloc] initWithFrame:CGRectMake(x + 6, 0, 150, 212)];
        sv.layer.cornerRadius = 6.0;
        sv.clipsToBounds = YES;
        sv.backgroundColor = [UIColor colorWithWhite:0.9 alpha:1.0];
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:sURL]]];
            if (img) dispatch_async(dispatch_get_main_queue(), ^{ sv.image = img; });
        });
        [shots addSubview:sv];
        x += 162;
    }
    shots.contentSize = CGSizeMake(x + 10, 220);
}

- (void)installTapped {
    NSString *manifest = [_app objectForKey:@"manifest"];
    if (manifest && manifest.length > 5) {
        NSString *url = [NSString stringWithFormat:@"itms-services://?action=download-manifest&url=%@", manifest];
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:url]];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"RetroStore"
                                                        message:@"Установка недоступна: файл пакета ещё не добавлен."
                                                       delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show];
    }
}

@end
