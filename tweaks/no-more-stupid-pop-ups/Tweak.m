#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>

static NSString * const NMPreferencesDomain = @"ru.nikita.no-more-stupid-pop-ups";
static NSString * const NMPreferencesPath = @"/var/mobile/Library/Preferences/ru.nikita.no-more-stupid-pop-ups.plist";
static IMP NMOriginalAlertShow = NULL;

typedef void (*NMHookMessageFunction)(Class, SEL, IMP, IMP *);

static BOOL NMShouldSuppressAlerts(void) {
    NSString *bundleIdentifier = [[NSBundle mainBundle] bundleIdentifier];
    if (bundleIdentifier.length == 0) {
        return NO;
    }

    NSDictionary *preferences = [NSDictionary dictionaryWithContentsOfFile:NMPreferencesPath];
    NSArray *blockedBundleIdentifiers = [preferences objectForKey:@"BlockedBundleIDs"];
    if (![blockedBundleIdentifiers isKindOfClass:[NSArray class]]) {
        CFStringRef domain = (__bridge CFStringRef)NMPreferencesDomain;
        CFPreferencesAppSynchronize(domain);
        CFPropertyListRef value = CFPreferencesCopyAppValue(CFSTR("BlockedBundleIDs"), domain);
        if (value != NULL && CFGetTypeID(value) == CFArrayGetTypeID()) {
            blockedBundleIdentifiers = (NSArray *)value;
        }
        if (value != NULL) {
            CFRelease(value);
        }
    }

    BOOL shouldSuppress = [blockedBundleIdentifiers containsObject:bundleIdentifier];
    return shouldSuppress;
}

static void NMAlertViewShow(id self, SEL selector) {
    if (NMShouldSuppressAlerts()) {
        return;
    }
    if (NMOriginalAlertShow != NULL) {
        ((void (*)(id, SEL))NMOriginalAlertShow)(self, selector);
    }
}

__attribute__((constructor))
static void NMInitialize(void) {
    Class alertViewClass = objc_getClass("UIAlertView");
    if (alertViewClass == Nil) {
        return;
    }

    Method showMethod = class_getInstanceMethod(alertViewClass, @selector(show));
    if (showMethod == NULL) {
        return;
    }

    NMHookMessageFunction hookMessage = (NMHookMessageFunction)dlsym(RTLD_DEFAULT, "MSHookMessageEx");
    if (hookMessage != NULL) {
        hookMessage(alertViewClass, @selector(show), (IMP)NMAlertViewShow, &NMOriginalAlertShow);
    } else {
        NMOriginalAlertShow = method_setImplementation(showMethod, (IMP)NMAlertViewShow);
    }
}
