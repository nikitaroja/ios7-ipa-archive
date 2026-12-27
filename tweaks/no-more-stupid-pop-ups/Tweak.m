#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString * const NMPreferencesDomain = @"ru.nikita.no-more-stupid-pop-ups";
static IMP NMOriginalAlertShow = NULL;

static BOOL NMShouldSuppressAlerts(void) {
    NSString *bundleIdentifier = [[NSBundle mainBundle] bundleIdentifier];
    if (bundleIdentifier.length == 0) {
        return NO;
    }

    CFPropertyListRef value = CFPreferencesCopyAppValue(
        CFSTR("BlockedBundleIDs"),
        (__bridge CFStringRef)NMPreferencesDomain
    );
    if (value == NULL || CFGetTypeID(value) != CFArrayGetTypeID()) {
        if (value != NULL) {
            CFRelease(value);
        }
        return NO;
    }

    BOOL shouldSuppress = [(NSArray *)value containsObject:bundleIdentifier];
    CFRelease(value);
    return shouldSuppress;
}

static void NMAlertViewShow(id self, SEL selector) {
    if (NMShouldSuppressAlerts()) {
        return;
    }
    ((void (*)(id, SEL))NMOriginalAlertShow)(self, selector);
}

__attribute__((constructor))
static void NMInitialize(void) {
    Class alertViewClass = objc_getClass("UIAlertView");
    Method showMethod = alertViewClass == Nil
        ? NULL
        : class_getInstanceMethod(alertViewClass, @selector(show));
    if (showMethod != NULL) {
        NMOriginalAlertShow = method_setImplementation(showMethod, (IMP)NMAlertViewShow);
    }
}
