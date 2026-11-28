//  Author: flame
#import <Foundation/Foundation.h>

// SDK 未初始化
extern NSString *const ERROR_CODE_NOT_INIT;
// 参数错误
extern NSString *const ERROR_CODE_INVALID_PARAM;
// 无效的 App ID 或 App Key
extern NSString *const ERROR_CODE_INVALID_APP_ID;
// 广告位不存在
extern NSString *const ERROR_CODE_INVALID_AD_PLACEMENT;
// 不支持的聚合平台
extern NSString *const ERROR_CODE_UNSUPPORTED_PLATFORM;

// 网络错误
extern NSString *const ERROR_CODE_NETWORK_ERROR;

// —— IOS-NATIVE-S1 自渲染路径错误码（字符串值沿用 Banner 自渲染先例）——
// 广告位缓存已被消费 / 无可消费 Offer
extern NSString *const ERROR_CODE_NO_OFFER;
// 已确认无有效素材
extern NSString *const ERROR_CODE_NO_MATERIAL;
// 调用状态非法（生命周期错位 / 自渲染实例不支持的方法）
extern NSString *const ERROR_CODE_INVALID_STATE;
// 返回物料渲染类型不符（严格自渲染策略拒绝模板/未知物料）
extern NSString *const ERROR_CODE_RENDER_TYPE_MISMATCH;
// 渲染失败（S2 绑定/渲染期使用）
extern NSString *const ERROR_CODE_RENDER_FAILED;

