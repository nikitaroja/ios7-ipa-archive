#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>

@interface PSListController : UITableViewController
- (void)reloadSpecifiers;
@end

@interface PSSpecifier : NSObject
+ (instancetype)preferenceSpecifierNamed:(NSString *)name
                                  target:(id)target
                                     set:(SEL)setter
                                     get:(SEL)getter
                                  detail:(Class)detail
                                    cell:(Class)cell
                                    edit:(Class)edit;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (id)propertyForKey:(NSString *)key;
@end

static NSString * const NMPreferencesDomain = @"ru.nikita.no-more-stupid-pop-ups";

static void NMAddApplicationEntry(NSMutableArray *entries,
                                  NSMutableSet *bundleIdentifiers,
                                  NSString *name,
                                  NSString *bundleIdentifier) {
    if (name.length == 0 || bundleIdentifier.length == 0 ||
        [bundleIdentifiers containsObject:bundleIdentifier]) {
        return;
    }
    [bundleIdentifiers addObject:bundleIdentifier];
    [entries addObject:@{@"name": name, @"bundleIdentifier": bundleIdentifier}];
}

static void NMAddApplicationsFromDirectory(NSMutableArray *entries,
                                           NSMutableSet *bundleIdentifiers,
                                           NSString *directoryPath,
                                           BOOL containsAppContainers) {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSArray *children = [fileManager contentsOfDirectoryAtPath:directoryPath error:nil];
    for (NSString *child in children) {
        NSString *childPath = [directoryPath stringByAppendingPathComponent:child];
        NSArray *appPaths = [childPath.pathExtension isEqualToString:@"app"]
            ? [NSArray arrayWithObject:childPath]
            : nil;
        if (appPaths == nil && containsAppContainers) {
            NSMutableArray *containedApps = [NSMutableArray array];
            NSArray *containerContents = [fileManager contentsOfDirectoryAtPath:childPath error:nil];
            for (NSString *item in containerContents) {
                NSString *itemPath = [childPath stringByAppendingPathComponent:item];
                if ([itemPath.pathExtension isEqualToString:@"app"]) {
                    [containedApps addObject:itemPath];
                }
            }
            appPaths = containedApps;
        }
        for (NSString *appPath in appPaths) {
            NSString *infoPath = [appPath stringByAppendingPathComponent:@"Info.plist"];
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:infoPath];
            NSString *bundleIdentifier = [info objectForKey:@"CFBundleIdentifier"];
            NSString *name = [info objectForKey:@"CFBundleDisplayName"];
            if (name.length == 0) {
                name = [info objectForKey:@"CFBundleName"];
            }
            if (name.length == 0) {
                name = bundleIdentifier;
            }
            NMAddApplicationEntry(entries, bundleIdentifiers, name, bundleIdentifier);
        }
    }
}

@interface NoMoreStupidPopUpsController : PSListController {
    NSArray *_specifiers;
}
- (NSArray *)selectedBundleIdentifiers;
- (id)appEnabledForSpecifier:(PSSpecifier *)specifier;
- (void)setAppEnabled:(NSNumber *)enabled specifier:(PSSpecifier *)specifier;
@end

@implementation NoMoreStupidPopUpsController

- (NSArray *)specifiers {
    if (_specifiers != nil) {
        return _specifiers;
    }

    NSMutableArray *specifiers = [NSMutableArray array];
    PSSpecifier *group = [PSSpecifier preferenceSpecifierNamed:@"Disabled alerts"
                                                        target:nil
                                                           set:NULL
                                                           get:NULL
                                                        detail:Nil
                                                          cell:NSClassFromString(@"PSGroupCell")
                                                          edit:Nil];
    [group setProperty:@"Selected apps will no longer show UIAlertView pop-ups. Some apps may need these prompts to function correctly."
                forKey:@"footerText"];
    [specifiers addObject:group];

    NSMutableArray *appEntries = [NSMutableArray array];
    NSMutableSet *bundleIdentifiers = [NSMutableSet set];
    Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
    id workspace = [workspaceClass respondsToSelector:@selector(defaultWorkspace)]
        ? [workspaceClass performSelector:@selector(defaultWorkspace)]
        : nil;
    SEL applicationsSelector = @selector(allInstalledApplications);
    if (![workspace respondsToSelector:applicationsSelector]) {
        applicationsSelector = @selector(allApplications);
    }
    NSArray *applications = [workspace respondsToSelector:applicationsSelector]
        ? [workspace performSelector:applicationsSelector]
        : nil;
    if (applications.count == 0 && applicationsSelector != @selector(allApplications) &&
        [workspace respondsToSelector:@selector(allApplications)]) {
        applications = [workspace performSelector:@selector(allApplications)];
    }
    for (id application in applications) {
        SEL identifierSelector = @selector(applicationIdentifier);
        if (![application respondsToSelector:identifierSelector]) {
            identifierSelector = @selector(bundleIdentifier);
        }
        if (![application respondsToSelector:identifierSelector] ||
            ![application respondsToSelector:@selector(localizedName)]) {
            continue;
        }
        NSString *bundleIdentifier = [application performSelector:identifierSelector];
        NSString *name = [application performSelector:@selector(localizedName)];
        NMAddApplicationEntry(appEntries, bundleIdentifiers, name, bundleIdentifier);
    }

    NMAddApplicationsFromDirectory(appEntries, bundleIdentifiers, @"/Applications", NO);
    NMAddApplicationsFromDirectory(appEntries, bundleIdentifiers, @"/var/mobile/Applications", YES);
    NMAddApplicationsFromDirectory(appEntries, bundleIdentifiers, @"/User/Applications", YES);

    [appEntries sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
        return [left[@"name"] localizedCaseInsensitiveCompare:right[@"name"]];
    }];

    if (appEntries.count == 0) {
        PSSpecifier *empty = [PSSpecifier preferenceSpecifierNamed:@"No installed apps found"
                                                            target:nil
                                                               set:NULL
                                                               get:NULL
                                                            detail:Nil
                                                              cell:NSClassFromString(@"PSTitleValueCell")
                                                              edit:Nil];
        [empty setProperty:@"Could not find installed apps. Reopen Settings after installing an app."
                    forKey:@"value"];
        [specifiers addObject:empty];
    }

    for (NSDictionary *entry in appEntries) {
        PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:entry[@"name"]
                                                               target:self
                                                                  set:@selector(setAppEnabled:specifier:)
                                                                  get:@selector(appEnabledForSpecifier:)
                                                               detail:Nil
                                                                 cell:NSClassFromString(@"PSSwitchCell")
                                                                 edit:Nil];
        [specifier setProperty:entry[@"bundleIdentifier"] forKey:@"bundleIdentifier"];
        [specifiers addObject:specifier];
    }

    _specifiers = [specifiers copy];
    return _specifiers;
}

- (NSArray *)selectedBundleIdentifiers {
    CFPropertyListRef value = CFPreferencesCopyAppValue(
        CFSTR("BlockedBundleIDs"),
        (__bridge CFStringRef)NMPreferencesDomain
    );
    if (value == NULL || CFGetTypeID(value) != CFArrayGetTypeID()) {
        if (value != NULL) {
            CFRelease(value);
        }
        return [NSArray array];
    }
    NSArray *identifiers = [(__bridge NSArray *)value copy];
    CFRelease(value);
    return [identifiers autorelease];
}

- (id)appEnabledForSpecifier:(PSSpecifier *)specifier {
    NSString *bundleIdentifier = [specifier propertyForKey:@"bundleIdentifier"];
    return [self.selectedBundleIdentifiers containsObject:bundleIdentifier]
        ? (id)[NSNumber numberWithBool:YES]
        : (id)[NSNumber numberWithBool:NO];
}

- (void)setAppEnabled:(NSNumber *)enabled specifier:(PSSpecifier *)specifier {
    NSString *bundleIdentifier = [specifier propertyForKey:@"bundleIdentifier"];
    NSMutableArray *identifiers = [[self.selectedBundleIdentifiers mutableCopy] autorelease];
    if ([enabled boolValue]) {
        if (![identifiers containsObject:bundleIdentifier]) {
            [identifiers addObject:bundleIdentifier];
        }
    } else {
        [identifiers removeObject:bundleIdentifier];
    }
    CFPreferencesSetAppValue(
        CFSTR("BlockedBundleIDs"),
        (__bridge CFArrayRef)identifiers,
        (__bridge CFStringRef)NMPreferencesDomain
    );
    CFPreferencesAppSynchronize((__bridge CFStringRef)NMPreferencesDomain);
}

- (void)dealloc {
    [_specifiers release];
    [super dealloc];
}

@end
