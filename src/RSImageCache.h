#import <UIKit/UIKit.h>

// Скачивает картинку (память → диск → сеть) и возвращает UIImage.
// Вызывать ТОЛЬКО с фонового потока — внутри сетевой запрос.
UIImage *RSImageForIcon(NSString *urlString);
