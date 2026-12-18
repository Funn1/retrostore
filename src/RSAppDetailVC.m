#import "RSAppDetailVC.h"
#import <QuartzCore/QuartzCore.h>

@implementation RSAppDetailVC {
    NSDictionary *_app;
}

- (id)initWithApp:(NSDictionary *)app {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _app = [app retain];
        self.title = [_app objectForKey:@"name"];
    }
    return self;
}

- (void)dealloc {
    [_app release];
    [super dealloc];
}

- (void)loadView {
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    scroll.alwaysBounceVertical = YES;
	scroll.backgroundColor = [UIColor whiteColor];
    self.view = scroll;
    [scroll release];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CGFloat w = 320;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 210)];
    [self.view addSubview:header];
    [header release];

    CAGradientLayer *grad = [CAGradientLayer layer];
    grad.frame = CGRectMake(0, 0, w, 210);
    grad.colors = [NSArray arrayWithObjects:
                   (id)[UIColor colorWithRed:0.13 green:0.42 blue:0.83 alpha:1.0].CGColor,
                   (id)[UIColor colorWithRed:0.05 green:0.22 blue:0.55 alpha:1.0].CGColor, nil];
    [self.view.layer insertSublayer:grad atIndex:0];

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(20, 32, 80, 80)];
    icon.layer.cornerRadius = 16.0;
    icon.clipsToBounds = YES;
    icon.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.25];
    NSString *iconUrl = [_app objectForKey:@"icon"];
    if (iconUrl && iconUrl.length > 5) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:iconUrl]]];
            if (img) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    icon.image = img;
                });
            }
        });
    }
    [self.view addSubview:icon];
    [icon release];

    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(114, 36, w - 134, 24)];
    name.text = [_app objectForKey:@"name"];
    name.font = [UIFont boldSystemFontOfSize:19];
    name.textColor = [UIColor whiteColor];
    name.backgroundColor = [UIColor clearColor];
    [self.view addSubview:name];
    [name release];

    UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(114, 62, w - 134, 18)];
    meta.text = [NSString stringWithFormat:@"%@ · %@", [_app objectForKey:@"version"], [_app objectForKey:@"size"]];
    meta.font = [UIFont systemFontOfSize:13];
    meta.textColor = [UIColor colorWithWhite:0.9 alpha:1.0];
    meta.backgroundColor = [UIColor clearColor];
    [self.view addSubview:meta];
    [meta release];

    UILabel *cat = [[UILabel alloc] initWithFrame:CGRectMake(114, 82, w - 134, 18)];
    cat.text = [_app objectForKey:@"category"];
    cat.font = [UIFont systemFontOfSize:13];
    cat.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    cat.backgroundColor = [UIColor clearColor];
    [self.view addSubview:cat];
    [cat release];

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    btn.frame = CGRectMake(114, 118, 160, 42);
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [btn setTitle:@"СКАЧАТЬ" forState:UIControlStateNormal];
    [btn addTarget:self action:@selector(downloadTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:btn];

    UILabel *descTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 226, w - 32, 22)];
    descTitle.text = @"Описание";
    descTitle.font = [UIFont boldSystemFontOfSize:16];
    descTitle.textColor = [UIColor colorWithWhite:0.3 alpha:1.0];
    [self.view addSubview:descTitle];
    [descTitle release];

    UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, 252, w - 32, 40)];
    desc.text = [_app objectForKey:@"desc"];
    if (!desc.text || desc.text.length == 0) desc.text = @"Описание отсутствует.";
    desc.font = [UIFont systemFontOfSize:14];
    desc.textColor = [UIColor colorWithWhite:0.35 alpha:1.0];
    desc.numberOfLines = 0;
    desc.lineBreakMode = NSLineBreakByWordWrapping;
    CGFloat h = [desc sizeThatFits:CGSizeMake(w - 32, CGFLOAT_MAX)].height;
    desc.frame = CGRectMake(16, 252, w - 32, h + 4);
    [self.view addSubview:desc];
    [desc release];

    UIScrollView *scroll = (UIScrollView *)self.view;
    scroll.contentSize = CGSizeMake(w, 252 + h + 40);
}

- (void)downloadTapped {
    NSString *url = [_app objectForKey:@"url"];
    if (!url || url.length < 5) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Нет ссылки"
                                                        message:@"Для этого приложения пока не задана ссылка на загрузку."
                                                       delegate:nil
                                              cancelButtonTitle:@"Ок"
                                              otherButtonTitles:nil];
        [alert show];
        [alert release];
        return;
    }
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:url]];
}

@end
