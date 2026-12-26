#import "IPAArchiveAppDelegate.h"
#import "IPAArchiveViewController.h"

@implementation IPAArchiveAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    _window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    IPAArchiveViewController *controller = [[IPAArchiveViewController alloc] init];
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
    [_window addSubview:navigation.view];
    _window.rootViewController = navigation;
    [_window makeKeyAndVisible];
    [controller release];
    [navigation release];
    return YES;
}

- (void)applicationWillTerminate:(UIApplication *)application {
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)dealloc {
    [_window release];
    [super dealloc];
}

@end
