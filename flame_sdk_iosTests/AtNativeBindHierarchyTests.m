//
//  AtNativeBindHierarchyTests.m
//  flame_sdk_iosTests
//
//  IOS-NATIVE-S2: runtime hierarchy validation of the binder (pure checks).
//

#import <XCTest/XCTest.h>
#import "SelfRenderTestSupport.h"

// 内部校验枚举与入口（按实现数值一致声明）
typedef NS_ENUM(NSInteger, AtNativeBindValidationErrorLocal) {
    LocalBindOk = 0,
    LocalBindNilSlots = 1,
    LocalBindMissingContainer = 2,
    LocalBindMissingAdRoot = 3,
    LocalBindRootEqualsContainer = 4,
    LocalBindZeroSizeRoot = 5,
    LocalBindSlotOutsideRoot = 6,
    LocalBindClickableOutsideRoot = 7,
    LocalBindRootAlreadyBound = 8,
};

@interface UIView (BindHierarchyProbe)
@end
@implementation UIView (BindHierarchyProbe)
@end

@interface AtNativeSelfRenderBinderProxy : NSObject
+ (NSInteger)validateRuntimeHierarchy:(id)slots adRootAlreadyMounted:(BOOL)mounted;
+ (nullable NSString *)validationDescription:(NSInteger)result;
@end
@implementation AtNativeSelfRenderBinderProxy
+ (NSInteger)validateRuntimeHierarchy:(id)slots adRootAlreadyMounted:(BOOL)mounted {
    Class cls = NSClassFromString(@"AtNativeSelfRenderBinder");
    SEL sel = NSSelectorFromString(@"validateRuntimeHierarchy:adRootAlreadyMounted:");
    NSMethodSignature *sig = [cls methodSignatureForSelector:sel];
    if (sig == nil) { abort(); }
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    [inv setTarget:cls];
    [inv setSelector:sel];
    [inv setArgument:&slots atIndex:2];
    [inv setArgument:&mounted atIndex:3];
    [inv invoke];
    NSInteger ret = -1;
    [inv getReturnValue:&ret];
    return ret;
}
+ (nullable NSString *)validationDescription:(NSInteger)result {
    Class cls = NSClassFromString(@"AtNativeSelfRenderBinder");
    SEL sel = NSSelectorFromString(@"validationDescription:");
    NSMethodSignature *sig = [cls methodSignatureForSelector:sel];
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    [inv setTarget:cls];
    [inv setSelector:sel];
    [inv setArgument:&result atIndex:2];
    [inv invoke];
    NSString *ret = nil;
    [inv getReturnValue:&ret];
    return ret;
}
@end

@interface AtNativeBindHierarchyTests : XCTestCase
@property (nonatomic, strong) NSMutableArray<UIView *> *refs;
@end

@implementation AtNativeBindHierarchyTests

- (void)setUp {
    [super setUp];
    self.refs = [NSMutableArray array];
}

- (UIView *)retain:(UIView *)v {
    [self.refs addObject:v];
    return v;
}

- (FlameNativeAdRenderSlots *)validSlots {
    UIView *container = [self retain:[[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 250)]];
    UIView *root = [self retain:[[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 250)]];
    UIButton *close = [self retain:[[UIButton alloc] initWithFrame:CGRectMake(290, 4, 24, 24)]];
    UILabel *title = [self retain:[[UILabel alloc] initWithFrame:CGRectMake(8, 8, 200, 20)]];
    UIView *cta = [self retain:[[UIView alloc] initWithFrame:CGRectMake(8, 200, 100, 32)]];
    [root addSubview:title];
    [root addSubview:cta];
    [root addSubview:close];
    FlameNativeAdRenderSlots *slots = [[FlameNativeAdRenderSlots alloc] init];
    slots.containerView = container;
    slots.adRootView = root;
    slots.dislikeButton = close;
    slots.titleLabel = title;
    slots.clickableViews = @[ title, cta ];
    return slots;
}

- (NSInteger)validate:(FlameNativeAdRenderSlots *)slots mounted:(BOOL)mounted {
    return [AtNativeSelfRenderBinderProxy validateRuntimeHierarchy:slots adRootAlreadyMounted:mounted];
}

- (void)testValidSlotsPass {
    XCTAssertEqual([self validate:[self validSlots] mounted:NO], LocalBindOk);
}

- (void)testNilSlots {
    XCTAssertEqual([self validate:nil mounted:NO], LocalBindNilSlots);
}

- (void)testMissingContainer {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.containerView = nil;
    XCTAssertEqual([self validate:s mounted:NO], LocalBindMissingContainer);
}

- (void)testMissingRoot {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.adRootView = nil;
    XCTAssertEqual([self validate:s mounted:NO], LocalBindMissingAdRoot);
}

- (void)testRootEqualsContainerRejected {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.adRootView = s.containerView;
    XCTAssertEqual([self validate:s mounted:NO], LocalBindRootEqualsContainer);
}

- (void)testAlreadyMountedRootRejected {
    XCTAssertEqual([self validate:[self validSlots] mounted:YES], LocalBindRootAlreadyBound);
}

- (void)testZeroSizeRootRejected {
    FlameNativeAdRenderSlots *s = [self validSlots];
    s.adRootView.frame = CGRectZero;
    XCTAssertEqual([self validate:s mounted:NO], LocalBindZeroSizeRoot);
}

- (void)testSlotOutsideRootRejected {
    FlameNativeAdRenderSlots *s = [self validSlots];
    UIView *orphan = [self retain:[[UILabel alloc] initWithFrame:CGRectMake(0, 0, 10, 10)]];
    s.titleLabel = (UILabel *)orphan;
    XCTAssertEqual([self validate:s mounted:NO], LocalBindSlotOutsideRoot);
}

- (void)testClickableOutsideRootRejected {
    FlameNativeAdRenderSlots *s = [self validSlots];
    UIView *orphan = [self retain:[[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)]];
    s.clickableViews = @[ orphan ];
    XCTAssertEqual([self validate:s mounted:NO], LocalBindClickableOutsideRoot);
}

- (void)testValidationDescriptionNonNil {
    XCTAssertNotNil([AtNativeSelfRenderBinderProxy validationDescription:LocalBindRootAlreadyBound]);
}

@end
