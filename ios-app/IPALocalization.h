#import <Foundation/Foundation.h>

static inline NSString *IPALanguageCode(void) {
    NSString *language = [[NSUserDefaults standardUserDefaults] stringForKey:@"IPALanguage"];
    if (![language isEqualToString:@"en"] && ![language isEqualToString:@"ru"]) {
        NSString *preferred = [[[NSLocale preferredLanguages] objectAtIndex:0] lowercaseString];
        language = [preferred hasPrefix:@"ru"] ? @"ru" : @"en";
    }
    return language;
}

static inline NSString *IPALocalizedString(NSString *key) {
    NSString *languagePath = [[NSBundle mainBundle] pathForResource:IPALanguageCode() ofType:@"lproj"];
    NSBundle *languageBundle = languagePath ? [NSBundle bundleWithPath:languagePath] : [NSBundle mainBundle];
    return [languageBundle localizedStringForKey:key value:nil table:nil];
}
