# 小花心选 Android（Flutter）

根据 `/Users/a1/Desktop/WangYuJing/xxjs` 的 iOS 项目迁移的 Flutter Android 客户端。

正式 Android 包名：`com.app.rhxj`

## 已实现功能

- 首页分类、商品分页、横向头图、回到顶部
- 商品搜索、商品详情、多图预览、SKU 与数量选择
- 验证码登录、密码登录、登录协议与隐私政策
- 商品收藏、消息通知、个人资料与头像上传
- 购物车增删、勾选、全选、数量修改与结算
- 收货地址新增、编辑、删除、省市区选择、通讯录导入
- 天地图选点、POI 搜索和当前位置定位
- 结算下单、库存校验、订单确认
- 支付宝 App 拉起、支付结果轮询与订单状态回查
- 订单列表、订单详情、取消订单、确认收货
- 退款/售后申请、列表、详情与撤销
- 修改密码、账号注销、缓存清理、系统设置入口
- 客服 H5、借款服务 H5 与 Android 版本更新检查

## 工程配置

服务端地址、OSS 地址、天地图 Key 和支付宝 App ID 集中在：

`lib/core/app_config.dart`

登录态与用户资料使用 `shared_preferences` 保存在本地。接口沿用 iOS 项目现有服务端。

## 开发和构建

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d <android-device-id>
```

构建安装包：

```bash
flutter build apk --release --split-per-abi
```

产物位于：

- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`
- `build/app/outputs/flutter-apk/app-x86_64-release.apk`

当前 `android/app/build.gradle.kts` 的 release 配置沿用了 Flutter 模板的调试签名。正式上架前需要替换为自己的 Android 签名证书。

## 安卓权限

- 网络
- 粗略/精确位置（天地图定位）
- 相机和图片读取（头像选择，由系统图片选择器处理）
- 通讯录使用 Android 系统 `ACTION_PICK`，只读取用户主动选择的联系人
- 支付宝通过外部 App Intent 拉起
