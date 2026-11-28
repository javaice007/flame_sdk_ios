//
//  AtNativeSelfRenderRequestContext.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S1
//

#import "AtNativeSelfRenderRequestContext.h"
#import "FlameNativeSelfRenderAdapterProtocol.h"
#import "FlameAdRevenueInfo+Internal.h"

#import "AtNativeAdapter.h"

@interface AtNativeSelfRenderRequestContext ()
@property (nonatomic, copy, readwrite) NSString *requestId;
@property (nonatomic, assign, readwrite) NSInteger generation;
@property (nonatomic, assign, readwrite) BOOL invalidated;
@property (nonatomic, weak, nullable) AtNativeAdapter *owner;
@property (nonatomic, weak, nullable) id<FlameNativeSelfRenderEventSink> sink;
@end

@implementation AtNativeSelfRenderRequestContext

- (instancetype)initWithGeneration:(NSInteger)generation
                             owner:(AtNativeAdapter *)owner
                              sink:(id<FlameNativeSelfRenderEventSink>)sink {
    self = [super init];
    if (self) {
        _requestId = [[NSUUID UUID] UUIDString];
        _generation = generation;
        _owner = owner;
        _sink = sink;
    }
    return self;
}

- (void)invalidate {
    _invalidated = YES;
}

#pragma mark - ATAdLoadingDelegate

- (void)didFinishLoadingADWithPlacementID:(NSString *)placementID {
    #if DEBUG
    NSLog(@"[FlameSDK][S2Diag] ctx=%@ didFinishLoading thread=%@ invalidated=%d",
          self.requestId ?: @"-", [NSThread isMainThread] ? @"main" : @"bg", _invalidated);
    #endif
    if (_invalidated) {
        [_owner adapterDrainContext:self];
        return;
    }
    [_owner adapterContext:self didFinishLoadingADWithPlacementID:placementID];
}

- (void)didFailToLoadADWithPlacementID:(NSString *)placementID error:(NSError *)error {
    if (_invalidated) {
        [_owner adapterDrainContext:self];
        return;
    }
    [_owner adapterContext:self didFailToLoadADWithPlacementID:placementID error:error];
}

- (void)didRevenueForPlacementID:(NSString *)placementID extra:(NSDictionary *)extra {
    if (_invalidated) {
        [_owner adapterDrainContext:self];
        return;
    }
    [_owner adapterContext:self revenueForPlacementID:placementID extra:extra];
}

@end
