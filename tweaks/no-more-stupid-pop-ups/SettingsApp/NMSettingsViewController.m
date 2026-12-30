#import "NMSettingsViewController.h"
#import <CoreFoundation/CoreFoundation.h>

static NSString * const NMPreferencesDomain = @"ru.nikita.no-more-stupid-pop-ups";

static void NMAddApplicationEntry(NSMutableArray *entries,
                                  NSMutableSet *bundleIdentifiers,
                                  NSString *name,
                                  NSString *bundleIdentifier) {
    if (name.length == 0 || bundleIdentifier.length == 0 ||
        [bundleIdentifiers containsObject:bundleIdentifier] ||
        [bundleIdentifier isEqualToString:@"ru.nikita.no-more-stupid-pop-ups.settings"]) {
        return;
    }
    [bundleIdentifiers addObject:bundleIdentifier];
    [entries addObject:[NSDictionary dictionaryWithObjectsAndKeys:
        name, @"name", bundleIdentifier, @"bundleIdentifier", nil]];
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
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:
                [appPath stringByAppendingPathComponent:@"Info.plist"]];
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

@implementation NMSettingsViewController

- (id)initWithStyle:(UITableViewStyle)style {
    self = [super initWithStyle:style];
    if (self) {
        _blockedBundleIdentifiers = [[NSMutableSet alloc] init];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"APP_TITLE", nil);
    self.tableView.rowHeight = 52.0;
    self.tableView.sectionHeaderHeight = 36.0;

    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 44)];
    _searchBar.delegate = self;
    _searchBar.placeholder = NSLocalizedString(@"SEARCH_APPS", nil);
    self.tableView.tableHeaderView = _searchBar;

    CFPropertyListRef saved = CFPreferencesCopyAppValue(
        CFSTR("BlockedBundleIDs"),
        (__bridge CFStringRef)NMPreferencesDomain
    );
    if (saved != NULL && CFGetTypeID(saved) == CFArrayGetTypeID()) {
        [_blockedBundleIdentifiers addObjectsFromArray:(NSArray *)saved];
    }
    if (saved != NULL) {
        CFRelease(saved);
    }

    NSMutableArray *applications = [NSMutableArray array];
    NSMutableSet *bundleIdentifiers = [NSMutableSet set];
    Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
    id workspace = [workspaceClass respondsToSelector:@selector(defaultWorkspace)]
        ? [workspaceClass performSelector:@selector(defaultWorkspace)]
        : nil;
    SEL selector = @selector(allInstalledApplications);
    if (![workspace respondsToSelector:selector]) {
        selector = @selector(allApplications);
    }
    NSArray *installedApplications = [workspace respondsToSelector:selector]
        ? [workspace performSelector:selector]
        : nil;
    if (installedApplications.count == 0 && selector != @selector(allApplications) &&
        [workspace respondsToSelector:@selector(allApplications)]) {
        installedApplications = [workspace performSelector:@selector(allApplications)];
    }
    for (id application in installedApplications) {
        SEL identifierSelector = @selector(applicationIdentifier);
        if (![application respondsToSelector:identifierSelector]) {
            identifierSelector = @selector(bundleIdentifier);
        }
        if (![application respondsToSelector:identifierSelector] ||
            ![application respondsToSelector:@selector(localizedName)]) {
            continue;
        }
        NMAddApplicationEntry(applications, bundleIdentifiers,
            [application performSelector:@selector(localizedName)],
            [application performSelector:identifierSelector]);
    }
    NMAddApplicationsFromDirectory(applications, bundleIdentifiers, @"/Applications", NO);
    NMAddApplicationsFromDirectory(applications, bundleIdentifiers, @"/var/mobile/Applications", YES);
    NMAddApplicationsFromDirectory(applications, bundleIdentifiers, @"/User/Applications", YES);
    [applications sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
        return [[left objectForKey:@"name"] localizedCaseInsensitiveCompare:[right objectForKey:@"name"]];
    }];
    _allApplications = [applications copy];
    _visibleApplications = [_allApplications retain];
    [self.tableView reloadData];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    if (searchText.length == 0) {
        [_visibleApplications release];
        _visibleApplications = [_allApplications retain];
    } else {
        NSPredicate *predicate = [NSPredicate predicateWithBlock:^BOOL(NSDictionary *entry, NSDictionary *bindings) {
            return [[entry objectForKey:@"name"] rangeOfString:searchText
                options:NSCaseInsensitiveSearch].location != NSNotFound;
        }];
        [_visibleApplications release];
        _visibleApplications = [[_allApplications filteredArrayUsingPredicate:predicate] retain];
    }
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return MAX((NSUInteger)1, _visibleApplications.count);
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return NSLocalizedString(@"SELECT_APPS", nil);
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return NSLocalizedString(@"APP_FOOTER", nil);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellIdentifier = @"Application";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellIdentifier];
    if (cell == nil) {
        cell = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                       reuseIdentifier:cellIdentifier] autorelease];
        UISwitch *toggle = [[[UISwitch alloc] initWithFrame:CGRectMake(0, 0, 0, 0)] autorelease];
        [toggle addTarget:self action:@selector(applicationSwitchChanged:)
         forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
    }
    UISwitch *toggle = (UISwitch *)cell.accessoryView;
    if (_visibleApplications.count == 0) {
        cell.textLabel.text = NSLocalizedString(@"NO_APPS", nil);
        toggle.hidden = YES;
        return cell;
    }
    NSDictionary *application = [_visibleApplications objectAtIndex:indexPath.row];
    NSString *bundleIdentifier = [application objectForKey:@"bundleIdentifier"];
    cell.textLabel.text = [application objectForKey:@"name"];
    toggle.hidden = NO;
    toggle.tag = indexPath.row;
    toggle.accessibilityLabel = [application objectForKey:@"name"];
    [toggle setOn:[_blockedBundleIdentifiers containsObject:bundleIdentifier] animated:NO];
    return cell;
}

- (void)applicationSwitchChanged:(UISwitch *)sender {
    if (sender.tag < 0 || (NSUInteger)sender.tag >= _visibleApplications.count) {
        return;
    }
    NSString *bundleIdentifier = [[_visibleApplications objectAtIndex:sender.tag]
        objectForKey:@"bundleIdentifier"];
    if (sender.on) {
        [_blockedBundleIdentifiers addObject:bundleIdentifier];
    } else {
        [_blockedBundleIdentifiers removeObject:bundleIdentifier];
    }

    NSArray *identifiers = [_blockedBundleIdentifiers allObjects];
    CFPreferencesSetAppValue(CFSTR("BlockedBundleIDs"),
        (__bridge CFArrayRef)identifiers, (__bridge CFStringRef)NMPreferencesDomain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)NMPreferencesDomain);

    NSDictionary *preferences = [NSDictionary dictionaryWithObject:identifiers
        forKey:@"BlockedBundleIDs"];
    if (![preferences writeToFile:@"/var/mobile/Library/Preferences/ru.nikita.no-more-stupid-pop-ups.plist"
                        atomically:YES]) {
        NSLog(@"No More Stupid Pop-ups: unable to write the shared preferences file.");
    }
}

- (void)dealloc {
    [_allApplications release];
    [_visibleApplications release];
    [_blockedBundleIdentifiers release];
    [_searchBar release];
    [super dealloc];
}

@end
