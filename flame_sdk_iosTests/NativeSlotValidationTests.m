//
//  NativeSlotValidationTests.m
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S1: slot contract validation (frozen in S1, enforced in S2).
//

#import <XCTest/XCTest.h>
#import "SelfRenderTestSupport.h"

// 内部校验（按选择器访问；数值与实现一致）
typedef NS_ENUM(NSInteger, FlameNativeAdSlotValidationErrorLocal) {
    LocalOk = 0,
    LocalNilSlots = 1,
    LocalMissingContainerView = 2,
    LocalMissingAdRootView = 3,
    LocalMissingDislikeButton = 4,
    LocalEmptyClickables = 6,
    LocalIllegalClickableView = 7,
    LocalMissingMediaSlotWhenRequired = 8,
};

@interface FlameNativeAdRenderSlots (TestValidation)
+ (NSInteger)validateForBinding:(nullable FlameNativeAdRenderSlots *)slots mediaRequired:(BOOL)mediaRequired;
+ (nullable NSString *)validationFailureDescription:(NSInteger)result;
@end

@interface NativeSlotValidationTests : XCTestCase
@property (nonatomic, strong) UIView *containerView;
@property (nonatomic, strong) UIView *adRootView;
@property (nonatomic, strong) UIButton *dislikeButton;
@property (nonatomic, strong) UIView *ctaView;
@property (nonatomic, strong) UIView *mediaView;
@end

@implementation NativeSlotValidationTests

- (FlameNativeAdRenderSlots *)validSlots {
    // weak 插槽属性需要测试用例持有强引用，防止立即释放
    self.containerView = [[UIView alloc] init];
    self.adRootView = [[UIView alloc] init];
    self.dislikeButton = [[UIButton alloc] init];
    self.ctaView = [[UIView alloc] init];
    self.mediaView = [[UIView alloc] init];
    [self.adRootView addSubview:self.ctaView];
    FlameNativeAdRenderSlots *slots = [[FlameNativeAdRenderSlots alloc] init];
    slots.containerView = self.containerView;
    slots.adRootView = self.adRootView;
    slots.dislikeButton = self.dislikeButton;
    slots.mediaSlotView = self.mediaView;
    slots.clickableViews = @[ self.ctaView ];
    return slots;
}

- (NSInteger)validate:(FlameNativeAdRenderSlots *)slots mediaRequired:(BOOL)required {
    return [FlameNativeAdRenderSlots validateForBinding:slots mediaRequired:required];
}

- (void)testNilSlots {
    XCTAssertEqual([self validate:nil mediaRequired:NO], LocalNilSlots);
}

- (void)testMissingContainer {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.containerView = nil;
    XCTAssertEqual([self validate:s mediaRequired:NO], LocalMissingContainerView);
}

- (void)testMissingAdRoot {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.adRootView = nil;
    XCTAssertEqual([self validate:s mediaRequired:NO], LocalMissingAdRootView);
}

- (void)testMissingDislikeButton {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.dislikeButton = nil;
    XCTAssertEqual([self validate:s mediaRequired:NO], LocalMissingDislikeButton);
}

- (void)testEmptyClickablesRejected {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.clickableViews = @[];
    XCTAssertEqual([self validate:s mediaRequired:NO], LocalEmptyClickables);
}

- (void)testIllegalClickablesLeaveNoValidEntry {
    FlameNativeAdRenderSlots *s = [self validSlots];
    // 仅包含非法条目（根视图 + 关闭按钮）→ 过滤后为空 → EmptyClickables
    s.clickableViews = @[ self.adRootView, self.dislikeButton ];
    XCTAssertEqual([self validate:s mediaRequired:NO], LocalEmptyClickables);
}

- (void)testLegalCtaIsAccepted {
    FlameNativeAdRenderSlots *s = [self validSlots];
    XCTAssertEqual([self validate:s mediaRequired:NO], LocalOk);
}

- (void)testMediaRequiredButMissing {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.mediaSlotView = nil;
    XCTAssertEqual([self validate:s mediaRequired:YES], LocalMissingMediaSlotWhenRequired);
    s.mediaSlotView = self.mediaView;   // strong ref，防止 weak 立即释放
    XCTAssertEqual([self validate:s mediaRequired:YES], LocalOk);
}

- (void)testFailureDescriptionIsDiagnostic {
    NSString *desc = [FlameNativeAdRenderSlots validationFailureDescription:LocalMissingDislikeButton];
    XCTAssertNotNil(desc);
    XCTAssertGreaterThan(desc.length, 0);
}

@end
