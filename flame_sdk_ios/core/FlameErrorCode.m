//  Author: flame
#import "FlameErrorCode.h"

// SDK 未初始化
NSString *const ERROR_CODE_NOT_INIT = @"14000";
// 参数错误 (如宽高、用户信息等非法)
NSString *const ERROR_CODE_INVALID_PARAM = @"14002";
// 无效的 App ID 或 App Key
NSString *const ERROR_CODE_INVALID_APP_ID = @"14001";
// 广告位不存在
NSString *const ERROR_CODE_INVALID_AD_PLACEMENT = @"14004";
// 不支持的聚合平台
NSString *const ERROR_CODE_UNSUPPORTED_PLATFORM = @"14003";

// 网络错误
NSString *const ERROR_CODE_NETWORK_ERROR = @"15000";

// IOS-NATIVE-S1 自渲染路径
NSString *const ERROR_CODE_NO_OFFER = @"NO_OFFER";
NSString *const ERROR_CODE_NO_MATERIAL = @"NO_MATERIAL";
NSString *const ERROR_CODE_INVALID_STATE = @"INVALID_STATE";
NSString *const ERROR_CODE_RENDER_TYPE_MISMATCH = @"RENDER_TYPE_MISMATCH";
NSString *const ERROR_CODE_RENDER_FAILED = @"RENDER_FAILED";
