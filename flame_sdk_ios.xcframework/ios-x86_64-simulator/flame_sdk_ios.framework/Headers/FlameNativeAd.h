//
//  FlameNativeAd.h
//  flame_sdk_ios
//
//  Created by Flame on 2026/1/21.
//

#ifndef FlameNativeAd_h
#define FlameNativeAd_h

#import <UIKit/UIKit.h>

@class FlameNativeAdMaterial;
@class FlameAdRevenueInfo;

typedef NS_ENUM(NSInteger, FlameNativeRenderType) {
        FlameNativeRenderTypeSelfRender = 1,
        FlameNativeRenderTypeExpress = 2,
};

@protocol FlameNativeListener <NSObject>
/**
 * 广告加载成功回调
 */
- (void)onAdLoaded;

/**
 * 广告展示失败回调
 * @param code 错误码
 * @param desc 错误描述
 */
- (void)onAdError:(NSString *)code
             desc:(NSString *)desc;
/**
 * 广告展示回调
 */
- (void)onAdShow;

/**
 * 广告点击回调
 */
- (void)onAdClicked;

/**
 * 广告关闭回调
 */
- (void)onAdClosed;

@optional

// —— IOS-NATIVE-S1 宿主自渲染路径新增回调（全部可选；既有路径不触发）——

/// 素材快照就绪（prepareMaterial 成功后、主线程）
- (void)onAdMaterialReady:(FlameNativeAdMaterial *)material;
/// 插槽绑定并完成 SDK 渲染（S2 起触发；主线程）
- (void)onAdRenderSuccess;
/// 绑定/渲染失败（S2 起触发；主线程）
- (void)onAdRenderFailed:(NSString *)code desc:(NSString *)desc;
/// 收益事件（归属契约见 41 号文档；主线程）
- (void)onAdRevenue:(FlameAdRevenueInfo *)revenue;
/// 视频开始播放（S2 起触发；主线程）
- (void)onAdVideoStart;
/// 视频播放结束（S2 起触发；主线程；不等同于关闭，D1 决策）
- (void)onAdVideoEnd;
/// 落地页/详情页关闭（S2 起触发；主线程；不自动移除广告，D1 决策）
- (void)onAdDetailClosed;
@end

@protocol FlameNativeAd <NSObject>

/**
 * 加载广告
 * @param width 宽度
 * @param height 高度
 */
- (void)loadWithWidth:(CGFloat)width
               height:(CGFloat)height;

/**
 * 加载广告（带用户信息）
 * @param userId 用户 ID
 * @param userCustomData 用户自定义数据
 * @param width 宽度
 * @param height 高度
 */
- (void)loadWithUserId:(NSString *)userId
        userCustomData:(NSString *)userCustomData
                 width:(CGFloat)width
                height:(CGFloat)height;

/**
 * 是否正在加载中
 */
- (BOOL)isLoading;

/**
 * 广告是否准备好展示
 */
- (BOOL)isReady;

/**
 * 展示广告
 * @param container 承载广告的父视图 (对应 Android 的 FrameLayout)
 */
- (void)showInContainer:(UIView *)container;

/**
 * 设置原生广告首选渲染方式
 * 默认值为 FlameNativeRenderTypeSelfRender
 * 注意: 如果后台实际返回的素材类型与设置不一致, SDK 会自动降级到素材支持的渲染方式
 * @param renderType 原生广告首选渲染方式
 */
- (void)setRenderType:(FlameNativeRenderType)renderType;

/**
 * 移除广告视图
 */
- (void)remove;

/**
 * 销毁广告实例，释放资源
 */
- (void)destroy;

@end


#endif /* FlameNativeAd_h */
