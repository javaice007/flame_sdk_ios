//
//  AtNativeSelfRenderBinder+Testing.h
//  flame_sdk_ios
//
//  S3-R3：关闭组件手势生命周期确定性测试接缝（仅测试目标导入，不进公开 Headers）。
//

#import "AtNativeSelfRenderBinder.h"
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface AtNativeSelfRenderBinder (Testing)

/// S3-R3 测试用便捷初始化（nil 参数安全）
- (instancetype)initWithTestConfiguration;
// fl_installManagedCloseInteractionOnButton:inAdView: 和 fl_removeManagedCloseGesture 在 .m 中实现

/// 安装 Flame 受管关闭手势 + 仲裁第三方 tap 手势（幂等）
- (void)fl_installManagedCloseInteractionOnButton:(UIButton *)button inAdView:(UIView *)adView;
/// 移除 Flame 受管关闭手势
- (void)fl_removeManagedCloseGesture;
/// 模拟用户点击关闭（走生产 FLAME_USER_CLOSE 路径）
- (void)fl_handleManagedCloseTap:(id)sender;

/// 当前 Flame 手势引用（诊断用）
@property (nonatomic, strong, nullable) UITapGestureRecognizer *flameCloseGesture;

@end

NS_ASSUME_NONNULL_END
