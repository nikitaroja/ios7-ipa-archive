#import "IPAInstallOperation.h"
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <errno.h>
#import <fcntl.h>
#import <string.h>
#import <unistd.h>

static NSString *IPAInstallFailure(NSInteger code) {
    return [NSString stringWithFormat:NSLocalizedString(@"INSTALL_FAILED_CODE", nil), (long)code];
}

@interface IPAInstallOperation ()
- (void)finish:(BOOL)success message:(NSString *)message;
- (void)sendFileToInstaller;
@end

@implementation IPAInstallOperation

- (id)initWithURL:(NSURL *)url fileName:(NSString *)fileName completion:(IPAInstallCompletion)completion {
    self = [super init];
    if (self) {
        _fileName = [fileName copy];
        _completion = [completion copy];
        NSString *directory = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/IPAQueue"];
        [[NSFileManager defaultManager] createDirectoryAtPath:directory
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];
        NSString *safeName = [[fileName lastPathComponent] stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
        _filePath = [[directory stringByAppendingPathComponent:safeName] copy];
        NSURLRequest *request = [NSURLRequest requestWithURL:url
                                                 cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                             timeoutInterval:60.0];
        _connection = [[NSURLConnection alloc] initWithRequest:request delegate:self startImmediately:NO];
    }
    return self;
}

- (void)start {
    [_connection scheduleInRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    [_connection start];
}

- (void)connection:(NSURLConnection *)connection didReceiveResponse:(NSURLResponse *)response {
    if ([response isKindOfClass:[NSHTTPURLResponse class]] &&
        [(NSHTTPURLResponse *)response statusCode] != 200) {
        [connection cancel];
        [self finish:NO message:NSLocalizedString(@"DOWNLOAD_FAILED", nil)];
        return;
    }
    long long length = [response expectedContentLength];
    if (length > 1073741824LL) {
        [connection cancel];
        [self finish:NO message:NSLocalizedString(@"IPA_TOO_LARGE", nil)];
        return;
    }
    [[NSFileManager defaultManager] removeItemAtPath:_filePath error:nil];
    _output = [[NSOutputStream outputStreamToFileAtPath:_filePath append:NO] retain];
    [_output open];
    if (_output.streamStatus == NSStreamStatusError) {
        [connection cancel];
        [self finish:NO message:NSLocalizedString(@"DOWNLOAD_FAILED", nil)];
    }
}

- (void)connection:(NSURLConnection *)connection didReceiveData:(NSData *)data {
    const uint8_t *bytes = [data bytes];
    NSUInteger remaining = [data length];
    while (remaining > 0) {
        NSInteger written = [_output write:bytes maxLength:remaining];
        if (written <= 0) {
            [connection cancel];
            [self finish:NO message:NSLocalizedString(@"DOWNLOAD_FAILED", nil)];
            return;
        }
        bytes += written;
        remaining -= (NSUInteger)written;
    }
}

- (void)connectionDidFinishLoading:(NSURLConnection *)connection {
    [_output close];
    [_output release];
    _output = nil;
    [self performSelectorInBackground:@selector(sendFileToInstaller) withObject:nil];
}

- (void)connection:(NSURLConnection *)connection didFailWithError:(NSError *)error {
    [_output close];
    [_output release];
    _output = nil;
    [self finish:NO message:[error localizedDescription]];
}

- (void)sendFileToInstaller {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int socketFD = socket(AF_INET, SOCK_STREAM, 0);
    if (socketFD < 0) {
        [self performSelectorOnMainThread:@selector(finishInstallFailure:) withObject:IPAInstallFailure(errno) waitUntilDone:NO];
        [pool drain];
        return;
    }

    struct sockaddr_in address;
    memset(&address, 0, sizeof(address));
    address.sin_len = sizeof(address);
    address.sin_family = AF_INET;
    address.sin_port = htons(48271);
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);

    if (connect(socketFD, (struct sockaddr *)&address, sizeof(address)) != 0) {
        int errorCode = errno;
        close(socketFD);
        [self performSelectorOnMainThread:@selector(finishInstallFailure:) withObject:IPAInstallFailure(errorCode) waitUntilDone:NO];
        [pool drain];
        return;
    }

    NSString *tokenPath = [[[NSBundle mainBundle] bundlePath] stringByAppendingPathComponent:@"bridge.token"];
    NSData *tokenData = [NSData dataWithContentsOfFile:tokenPath];
    if ([tokenData length] != 32) {
        close(socketFD);
        [self performSelectorOnMainThread:@selector(finishInstallFailure:)
                               withObject:NSLocalizedString(@"INSTALLER_UNAVAILABLE", nil)
                            waitUntilDone:NO];
        [pool drain];
        return;
    }
    const unsigned char *tokenBytes = [tokenData bytes];
    NSMutableString *token = [NSMutableString stringWithCapacity:64];
    NSUInteger tokenIndex;
    for (tokenIndex = 0; tokenIndex < 32; tokenIndex += 1) {
        [token appendFormat:@"%02x", tokenBytes[tokenIndex]];
    }
    NSString *headerString = [NSString stringWithFormat:@"IPAARCHIVE/1 %@\n", token];
    const char *header = [headerString UTF8String];
    size_t headerLength = strlen(header);
    size_t headerOffset = 0;
    while (headerOffset < headerLength) {
        ssize_t written = write(socketFD, header + headerOffset, headerLength - headerOffset);
        if (written <= 0) {
            break;
        }
        headerOffset += (size_t)written;
    }
    if (headerOffset != headerLength) {
        close(socketFD);
        [self performSelectorOnMainThread:@selector(finishInstallFailure:) withObject:IPAInstallFailure(errno) waitUntilDone:NO];
        [pool drain];
        return;
    }

    int fileFD = open([_filePath fileSystemRepresentation], O_RDONLY);
    if (fileFD < 0) {
        int errorCode = errno;
        close(socketFD);
        [self performSelectorOnMainThread:@selector(finishInstallFailure:) withObject:IPAInstallFailure(errorCode) waitUntilDone:NO];
        [pool drain];
        return;
    }

    char buffer[32768];
    ssize_t length;
    BOOL sent = YES;
    while ((length = read(fileFD, buffer, sizeof(buffer))) > 0) {
        ssize_t offset = 0;
        while (offset < length) {
            ssize_t written = write(socketFD, buffer + offset, (size_t)(length - offset));
            if (written <= 0) {
                sent = NO;
                break;
            }
            offset += written;
        }
        if (!sent) {
            break;
        }
    }
    close(fileFD);
    shutdown(socketFD, SHUT_WR);
    if (!sent || length < 0) {
        int errorCode = errno;
        close(socketFD);
        [self performSelectorOnMainThread:@selector(finishInstallFailure:) withObject:IPAInstallFailure(errorCode) waitUntilDone:NO];
        [pool drain];
        return;
    }

    char response[128];
    ssize_t responseLength = read(socketFD, response, sizeof(response) - 1);
    close(socketFD);
    if (responseLength > 0) {
        response[responseLength] = '\0';
        NSString *result = [NSString stringWithUTF8String:response];
        BOOL success = [result hasPrefix:@"OK"];
        [self performSelectorOnMainThread:@selector(finishInstallResult:) withObject:[NSDictionary dictionaryWithObjectsAndKeys:[NSNumber numberWithBool:success], @"success", result, @"message", nil] waitUntilDone:NO];
    } else {
        [self performSelectorOnMainThread:@selector(finishInstallFailure:) withObject:NSLocalizedString(@"INSTALLER_UNAVAILABLE", nil) waitUntilDone:NO];
    }
    [pool drain];
}

- (void)finishInstallFailure:(NSString *)message {
    [self finish:NO message:message];
}

- (void)finishInstallResult:(NSDictionary *)result {
    NSString *message = [result objectForKey:@"message"];
    [self finish:[[result objectForKey:@"success"] boolValue]
         message:[message hasPrefix:@"OK"] ? NSLocalizedString(@"INSTALL_SUCCEEDED", nil) : IPAInstallFailure(1)];
}

- (void)finish:(BOOL)success message:(NSString *)message {
    if (_finished) {
        return;
    }
    [self retain];
    _finished = YES;
    [_connection cancel];
    if (_output) {
        [_output close];
        [_output release];
        _output = nil;
    }
    [[NSFileManager defaultManager] removeItemAtPath:_filePath error:nil];
    if (_completion) {
        _completion(success, message);
    }
    [self release];
}

- (void)dealloc {
    [_connection cancel];
    [_connection release];
    [_output close];
    [_output release];
    [[NSFileManager defaultManager] removeItemAtPath:_filePath error:nil];
    [_filePath release];
    [_fileName release];
    [_completion release];
    [super dealloc];
}

@end
