//
//  RSIcons.h
//  RetroStore
//
//  Контурные иконки вкладок в стиле App Store (iOS 7+): тонкие линии,
//  скругления, без заливки. Рисуются кодом — никаких картинок в бандле.
//  Цвет передаётся параметром: таббар на iOS 6 сам тонирует выбранную
//  иконку через selectedImageTintColor.
//

#import <UIKit/UIKit.h>

// Обзор — карточка «Today»: скруглённый квадрат, точка и две строки
static UIImage *RSIconHome(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
    UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 3, 22, 22)
                                                 cornerRadius:7.0];
    [color setStroke];
    p.lineWidth = 2.2;
    p.lineCapStyle = kCGLineCapRound;
    [p stroke];

    [color setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(8, 8, 4, 4)] fill];

    UIBezierPath *l1 = [UIBezierPath bezierPath];
    [l1 moveToPoint:CGPointMake(8, 17)];
    [l1 addLineToPoint:CGPointMake(20, 17)];
    l1.lineWidth = 2.2;
    l1.lineCapStyle = kCGLineCapRound;
    [l1 stroke];

    UIBezierPath *l2 = [UIBezierPath bezierPath];
    [l2 moveToPoint:CGPointMake(8, 20.5)];
    [l2 addLineToPoint:CGPointMake(15, 20.5)];
    l2.lineWidth = 2.2;
    l2.lineCapStyle = kCGLineCapRound;
    [l2 stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// Категории — сетка 2×2 из скруглённых квадратов
static UIImage *RSIconGrid(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
    [color setStroke];

    CGRect cells[4] = {
        CGRectMake(4,    4,    8,    8),
        CGRectMake(16,   4,    8,    8),
        CGRectMake(4,    16,   8,    8),
        CGRectMake(16,   16,   8,    8)
    };
    for (int i = 0; i < 4; i++) {
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:cells[i]
                                                     cornerRadius:2.5];
        p.lineWidth = 2.2;
        p.lineCapStyle = kCGLineCapRound;
        [p stroke];
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// Установленные — стрелка вниз в круге (как Updates в App Store)
static UIImage *RSIconUpdates(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
    [color setStroke];

    UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 22, 22)];
    ring.lineWidth = 2.2;
    ring.lineCapStyle = kCGLineCapRound;
    [ring stroke];

    UIBezierPath *arrow = [UIBezierPath bezierPath];
    [arrow moveToPoint:CGPointMake(14, 8)];
    [arrow addLineToPoint:CGPointMake(14, 17.5)];
    [arrow moveToPoint:CGPointMake(9.8, 13.3)];
    [arrow addLineToPoint:CGPointMake(14, 17.5)];
    [arrow addLineToPoint:CGPointMake(18.2, 13.3)];
    arrow.lineWidth = 2.2;
    arrow.lineCapStyle = kCGLineCapRound;
    arrow.lineJoinStyle = kCGLineJoinRound;
    [arrow stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// Поиск — лупа
static UIImage *RSIconSearch(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
    [color setStroke];

    UIBezierPath *ring = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(5, 5, 13, 13)];
    ring.lineWidth = 2.4;
    ring.lineCapStyle = kCGLineCapRound;
    [ring stroke];

    UIBezierPath *handle = [UIBezierPath bezierPath];
    [handle moveToPoint:CGPointMake(16.4, 16.4)];
    [handle addLineToPoint:CGPointMake(23, 23)];
    handle.lineWidth = 2.6;
    handle.lineCapStyle = kCGLineCapRound;
    [handle stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// Настройки — шестерёнка: внешнее кольцо, 8 зубцов, центр
static UIImage *RSIconGear(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    [color setStroke];

    CGPoint center = CGPointMake(14, 14);

    // Внешнее кольцо
    UIBezierPath *outer = [UIBezierPath bezierPath];
    [outer addArcWithCenter:center radius:8.5
                startAngle:0 endAngle:2 * M_PI clockwise:YES];
    outer.lineWidth = 2.2;
    outer.lineCapStyle = kCGLineCapRound;
    [outer stroke];

    // 8 зубцов: короткие радиальные линии
    for (int i = 0; i < 8; i++) {
        CGFloat a = i * M_PI / 4.0;
        UIBezierPath *t = [UIBezierPath bezierPath];
        [t moveToPoint:CGPointMake(center.x + 8.5 * cos(a), center.y + 8.5 * sin(a))];
        [t addLineToPoint:CGPointMake(center.x + 11.8 * cos(a), center.y + 11.8 * sin(a))];
        t.lineWidth = 2.4;
        t.lineCapStyle = kCGLineCapRound;
        [t stroke];
    }

    // Центр — кольцо поменьше
    UIBezierPath *inner = [UIBezierPath bezierPath];
    [inner addArcWithCenter:center radius:3.2
                 startAngle:0 endAngle:2 * M_PI clockwise:YES];
    inner.lineWidth = 2.2;
    [inner stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}
