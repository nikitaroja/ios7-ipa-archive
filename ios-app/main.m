#import <UIKit/UIKit.h>
#import "IPAArchiveAppDelegate.h"

int main(int argc, char *argv[]) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int result = UIApplicationMain(argc, argv, nil, NSStringFromClass([IPAArchiveAppDelegate class]));
    [pool drain];
    return result;
}
