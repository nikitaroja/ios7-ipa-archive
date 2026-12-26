#import <Foundation/Foundation.h>

typedef void (^IPAInstallCompletion)(BOOL success, NSString *message);

@interface IPAInstallOperation : NSObject {
    NSURLConnection *_connection;
    NSOutputStream *_output;
    NSString *_filePath;
    NSString *_fileName;
    IPAInstallCompletion _completion;
    BOOL _finished;
}

- (id)initWithURL:(NSURL *)url fileName:(NSString *)fileName completion:(IPAInstallCompletion)completion;
- (void)start;

@end
