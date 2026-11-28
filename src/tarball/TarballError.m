#import "TarballError.h"


NSErrorDomain const TarballErrorDomain = @"TarballErrorDomain";


NSError *tarballError(TarballErrorCode code, NSString *description)
{
    return [NSError errorWithDomain:TarballErrorDomain
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: description}];
}
