#import "NSURL+FileSyncing.h"


@implementation NSURL (FileSyncing)


- (NSURL *)filesURL;
{
    NSURLComponents *components = [NSURLComponents componentsWithURL:self
                                             resolvingAgainstBaseURL:YES];
    components.path = @"/files";
    return components.URL;
}


- (NSURL *)manifestURL;
{
    NSURLComponents *components = [NSURLComponents componentsWithURL:self
                                             resolvingAgainstBaseURL:YES];
    components.path = @"/manifest";
    return components.URL;
}


@end
