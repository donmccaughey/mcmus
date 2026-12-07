#import "SyncText.h"


SyncConfirmation SyncConfirmationFor(BOOL isPlaying, BOOL queueIsEmpty)
{
    if (isPlaying) return SyncConfirmationStopAndClear;
    if (!queueIsEmpty) return SyncConfirmationClear;
    return SyncConfirmationNone;
}


NSUInteger SyncedPercent(NSUInteger subtotal, NSUInteger total)
{
    if (!total) return 0;
    return (NSUInteger)lround(100.0 * (double)subtotal / (double)total);
}


NSString *SyncingDescription(NSString *fileShareName)
{
    return [NSString stringWithFormat:@"Syncing files from %@.", fileShareName];
}


NSString *SyncedDescription(NSUInteger percent, NSString *fileShareName)
{
    return [NSString stringWithFormat:@"Synced %lu%% of files from %@.",
                                      (unsigned long)percent,
                                      fileShareName];
}
