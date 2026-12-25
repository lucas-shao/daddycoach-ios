# DaddyCoach iPad 客户端

原生 SwiftUI 学习 iPad App。本仓库在阶段 0–1 工程骨架与阶段 1 核心闭环之上，交付 **阶段 3**：契约对齐（识别 JSON、`MATH_GUIDE`、说明 `version`、离线时间异常二次确认）、今日挑战与错题本、英文跟读闭环，以及家长设置 / 配对 / 隐私清理。

`.xcodeproj` **不入库**，由 XcodeGen 根据 `project.yml` 生成，避免 `.pbxproj` 冲突。

## 环境

- macOS + Xcode 16 或更新（iPadOS 17 SDK）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)（`brew install xcodegen`）
- 家庭学习设备：iPad，最低 **iPadOS 17.0**
- 纯 Swift 单测也可在安装了 Swift 工具链的 Linux 上运行

签名、Team、真机 UDID 留在本机，不要写进仓库。

## 生成工程并编译

在仓库根目录：

```bash
# 1. 纯 Swift Core 单测（Linux / macOS 均可）
swift test --package-path Packages/Core

# 2. 生成 Xcode 工程（不要手改 .pbxproj）
xcodegen generate --spec project.yml

# 3. 解析本地包并编译
xcodebuild -resolvePackageDependencies -project DaddyCoach.xcodeproj -scheme DaddyCoach
xcodebuild -project DaddyCoach.xcodeproj -scheme DaddyCoach \
  -destination "platform=iOS Simulator,name=iPad Pro 13-inch (M4)" build
```

用本机模拟器名称替换 destination。也可在 Xcode 打开 `DaddyCoach.xcodeproj`，选 iPad 模拟器后 Run。

## 本机后端联调（Debug）

1. Debug 模拟器在未传入 `DADDYCOACH_API_BASE_URL`（或值为空/非法）时，默认请求本机 `http://127.0.0.1:8080/api/v1`。因此 `xcrun simctl launch` 不带该变量时也会连本地后端。
2. 若要改指向，在 Xcode Scheme → Run → Arguments → Environment Variables 添加 `DADDYCOACH_API_BASE_URL`，或启动时传入合法 URL。只要传入合法 `http`/`https` 地址，就会优先使用传入值，包括显式指回 `https://daddycoach.me/api/v1` 或其他局域网地址。
3. 真机 Debug 与全部 Release 构建仍默认/固定使用 `https://daddycoach.me/api/v1`。真机 Debug 如需覆盖，同样传入合法的 `DADDYCOACH_API_BASE_URL`。
4. 用 iPad 模拟器 Run 时，客户端请求本机 `8080`；Info.plist 仅放开本地网络 ATS（`NSAllowsLocalNetworking`），未开启全局任意加载。

## 运行测试

```bash
# Core：业务日、DTO 信封、五条硬契约、Outbox、词对齐、圈选阈值、坐标换算、数学状态机、14 天提醒、Phase 3 契约与挑战/错题/无分隐藏/时间异常
swift test --package-path Packages/Core
bash Scripts/validate_linux.sh

# 模拟器 UI / AppleClient（需 macOS + Xcode）
xcodebuild -project DaddyCoach.xcodeproj -scheme DaddyCoach \
  -destination "platform=iOS Simulator,name=iPad Pro 13-inch (M4)" test
```

## 真机验收（Lucas）

1. Xcode 选择开发团队，连接家庭 iPad。
2. 首次启动应进入配对页；输入爸爸 H5 生成的配对码。成功后 Bearer 设备令牌写入 Keychain（`WhenUnlockedThisDeviceOnly`）。
3. 配对成功后拉取 `GET /family/bootstrap`，首页昵称与头像来自家庭配置，不写死示例名。
4. 检查横屏双栏、竖屏单列、旋转后仍停留在当前页。
5. 从首页点遍：周计划、成长记录（顶栏与底栏）、设置、钢琴 / 英文行、今日选择、换一换、今日挑战、未完成说明、数学、英文、记一下。所有入口应能进入对应页，无死链。
6. 留言卡默认不显示「自动转写」；仅当该条 `transcriptAvailable == true` 且 `transcript` 去空白后非空才出现折叠区。
7. 数学辅导「语音问问」确认后走 `POST /math/sessions/{id}/turns`，`action=ask`，`source=voice_on_device`，不上传原声。
8. 第 2 步起换题应提示「要换一道新题吗？刚才这道题会自动帮你保存」；原题保持 `IN_PROGRESS`。若服务端返回 `409` 且 `data.requiresConfirm=true`，客户端弹出同一确认。
9. 未完成说明成功文案为「谢谢你告诉爸爸，今天辛苦啦，先休息一下吧」（优先服务端 `successMessage`）。
10. 设置 → 家庭管理需家长验证后才能改昵称。
11. 相机 / 麦克风 / 语音识别仅在首次使用对应功能时申请。PhotosPicker 只读取用户选中项。
12. 本地通知按 Asia/Shanghai 预排未来 14 天；点击通知回到今日并突出未完成项。

后端基址：Release 与真机 Debug 默认 `https://daddycoach.me/api/v1`。Debug 模拟器默认 `http://127.0.0.1:8080/api/v1`，可用 `DADDYCOACH_API_BASE_URL` 覆盖为任意合法地址。

## 工程结构

```text
project.yml                 XcodeGen 规格（iPadOS 17、四向、权限文案）
App/                        App 入口与 Scene
Packages/Core/              纯 Swift：Domain / Wire DTO / Algorithms + Linux 单测
Packages/AppleClient/       SwiftUI、DesignSystem、SwiftData、网络、端侧能力、页面
UITests/                    启动冒烟
```

依赖方向：Feature → Domain / DesignSystem；Repositories → Domain、Wire 与系统适配器。`Core` 不依赖 SwiftUI / UIKit。

## 已落实的产品边界

| 边界 | 客户端行为 |
|---|---|
| B1 留言转写 | 默认隐藏；仅非空 `transcript` 且 `transcriptAvailable` 为 true 时渲染 |
| B2 语音问问 | 端侧识别，确认后按文本 `ask` 提交 |
| B3 中途换题 | 第 2 步起确认；原题保留 `IN_PROGRESS` |
| B4 说明成功 | 统一安抚长句 |
| B5 家庭配置 | 昵称、头像、语音走设置，可配置 |
| B6 AI 降级 | 只根据 `ai.status == "degraded"` |

## API 硬契约

1. 设备请求：`Authorization: Bearer <deviceToken>`（配对接口除外）
2. 写操作：`Idempotency-Key`
3. 播放：先 `POST /media/{id}/playback` 取短效地址，URL 只留内存
4. 数学换题：解析 `409` + `data.requiresConfirm`
5. AI 降级：`ai.status == "degraded"`

## 权限文案

`project.yml` 写入：

- `NSCameraUsageDescription`
- `NSPhotoLibraryUsageDescription`
- `NSMicrophoneUsageDescription`
- `NSSpeechRecognitionUsageDescription`

本地通知无单独 Info.plist 用途键，在设置或首次排程时申请。
