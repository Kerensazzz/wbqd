# 超话签到 iOS

微博超话自动签到 App（原生 SwiftUI，iOS 16+），支持**多账号切换、勾选超话、一键签到、全部账号签到、每日自动签到**，界面为移动端设计并自动适配深色模式。

仓库内置 **GitHub Actions 工作流**：导入 GitHub 后在云端 macOS 编译并导出 **未签名 `.ipa`**，再配合 Sideloadly / 爱思助手 / AltStore 即可安装到 iPhone，无需自己有 Mac。

---

## 功能

- **多账号**：添加多个微博账号，头像条 / 菜单一键切换；每个账号有独立的超话列表、勾选和签到状态
- **两种接入方式**：
  - **网页登录（推荐）**：App 内打开微博移动版登录页，登录成功后自动识别 Cookie 并添加账号
  - **粘贴 Cookie**：从电脑浏览器复制 `Cookie` 整行粘贴验证
- **超话管理**：自动同步账号关注的超话，支持搜索、全选、清空、手动刷新；选择会被记住
- **签到**：
  - 立即签到（当前账号已勾选的超话）
  - 全部账号签到（所有已勾选超话的账号，某个账号登录失效不会阻塞其他账号）
  - 双通道签到（新接口失败自动回退旧接口），每次签到间随机间隔，降低风控概率
- **自动签到**：每天固定时间签到；打开 App 时若已错过时间会自动补跑（iOS 不允许后台常驻，详见下文）
- **记录**：首页显示本次签到实时进度与逐条结果，并保留最近 500 条历史记录
- **界面**：橙色渐变主题、进度环、圆角卡片、暗黑模式

---

## 仓库结构

```
weibo-checkin-ios/
├── .github/workflows/build-ipa.yml   # 云端编译并导出未签名 ipa
├── project.yml                       # XcodeGen 工程描述（生成 .xcodeproj）
├── Support/Info.plist                # 应用信息
├── Sources/
│   ├── WeiboCheckinApp.swift         # 入口
│   ├── RootView.swift                # 底部标签栏 + 全局提示
│   ├── HomeView.swift                # 首页：账号条 / 一键签到 / 本次结果 / 已选超话
│   ├── TopicsView.swift              # 超话：搜索 / 全选 / 勾选 / 刷新
│   ├── MeView.swift                  # 我的：账号管理 / 自动签到 / 记录
│   ├── AddAccountSheet.swift         # 添加账号（WKWebView 网页登录 + 粘贴 Cookie）
│   ├── Store.swift                   # 数据持久化（JSON）+ 签到任务 + 自动补签
│   ├── WeiboClient.swift             # 微博接口客户端
│   ├── Models.swift                  # 数据模型
│   ├── Theme.swift                   # 配色 / 卡片 / 按钮 / 状态样式
│   └── Assets.xcassets/              # 应用图标
├── .gitignore
└── README.md
```

> `.xcodeproj` 不提交到仓库。本地开发或 CI 中都通过 `xcodegen generate` 根据 `project.yml` 生成。

---

## 导入 GitHub

新建一个空仓库（建议名为 `weibo-checkin-ios`，公开或私有均可），然后任选一种方式上传：

### 方式 A：网页上传（最简单）

1. 打开新建好的仓库 → **Add file → Upload files**
2. 把本目录里的**全部内容**（包含 `.github`、`Sources`、`Support`、`project.yml` 等）拖进上传框；如果是拖整个文件夹，确认 `.github` 也在其中
3. 提交到 `main` 分支

> 网页上传若不方便传 `.github` 隐藏目录，可以直接用方式 B / C；或者上传后手动在仓库里创建 `.github/workflows/build-ipa.yml` 并粘贴内容。

### 方式 B：GitHub Desktop

1. 打开 GitHub Desktop → **File → Add Local Repository**，选择本目录
2. 点击 **Publish repository** 推送到 GitHub（分支保持 `main`）

### 方式 C：命令行

```bash
cd weibo-checkin-ios
git remote add origin https://github.com/<你的用户名>/weibo-checkin-ios.git
git push -u origin main
```

---

## 云端编译出 ipa

推送到 `main` 后工作流会自动运行（也可以在仓库 **Actions → Build unsigned IPA → Run workflow** 手动触发）：

1. 进入仓库 **Actions** 页 → 打开最新的 **Build unsigned IPA** 运行记录
2. 等待几分钟（绿色对勾）
3. 页面底部 **Artifacts** → 下载 `WeiboCheckin-unsigned-ipa`
4. 解压得到 `WeiboCheckin-unsigned.ipa`

工作流会依次执行：`xcodegen generate` → `xcodebuild`（Release / iphoneos，关闭签名）→ 把 `.app` 打成 `Payload/` 并压缩成 ipa → 上传产物（保留 30 天）。

---

## 安装到 iPhone

导出的是**未签名 ipa**，不能直接安装，需要在自己的 Apple ID 下签名。任选一种工具（Windows 可用）：

| 工具 | 说明 |
| --- | --- |
| **Sideloadly**（推荐，Windows/Mac） | 电脑安装 Sideloadly（Windows 需先装 iTunes 组件），连上 iPhone，把 ipa 拖进去，填 Apple ID 和密码完成自签安装 |
| **爱思助手**（Windows） | 打开「工具箱 → IPA 签名」，导入 ipa，输入 Apple ID 签名后安装到设备 |
| **AltStore / SideStore** | 与 AltServer 配合，可在同一 Wi-Fi 下自动续签 |

注意事项：

- 首次打开签好的 App 若提示「未受信任的开发者」，到 iPhone **设置 → 通用 → VPN 与设备管理**，信任你的开发者证书后再打开
- 使用**免费 Apple ID** 签名，证书 **7 天后过期**，过期需重新用工具签名安装（可重新下载 Actions 产物或复用本地 ipa）；付费开发者账号（$99/年）有效期一年
- 如果用的是自己的 **Mac + Xcode**：安装 `xcodegen`（`brew install xcodegen`）→ 在本目录执行 `xcodegen generate` → 打开 `WeiboCheckin.xcodeproj` → Target `WeiboCheckin` → Signing & Capabilities 里选择你的 Team（免费 Apple ID 也可）→ 选择真机运行即可，无需走签名工具、不会 7 天过期
- 若提示 Bundle ID 冲突或被占用，可修改 `project.yml` 里的 `PRODUCT_BUNDLE_IDENTIFIER`（例如改成 `com.你的名字.weibocheckin`）后重新推送编译

---

## App 使用说明

1. **添加账号**：首页点「添加微博账号」或顶部账号条的「+」：
   - 「网页登录」：在 App 内打开的微博登录页登录，自动识别后即添加
   - 「粘贴 Cookie」：电脑浏览器登录 `m.weibo.cn`，按 `F12` → Network 刷新 → 复制某条请求的 `Cookie` 整行粘贴
2. **同步超话**：添加成功后会自动同步；之后可在「超话」页右上角点刷新按钮重新获取
3. **勾选超话**：在「超话」页搜索 / 全选 / 逐个勾选，选择实时保存
4. **签到**：
   - 首页「立即签到（N）」：给当前账号已勾选的超话签到，进度环和「本次签到」实时刷新
   - 「全部账号签到（M）」：所有勾选了超话的账号依次执行；某账号 Cookie 失效时只中止该账号并标红「登录失效」
5. **多账号切换**：点首页顶部头像条，或「超话」页右上角「切换账号」，或「我的」页点账号行
6. **自动签到**：「我的」页打开开关并选择时间。**iOS 不允许第三方 App 后台常驻**，因此机制是：打开 App / 回到前台时，若当天已过设定时间且还有账号没有自动签过，就立即补跑一次。需要严格按点后台执行的话，可配合电脑端版本使用
7. **更新/删除账号**：重新添加同一账号会自动更新 Cookie 并保留原勾选；在「我的」页点垃圾桶可删除账号（同时清除其数据）

数据只保存在手机 App 的沙盒目录，不会上传到任何服务器；Cookie 等同于登录凭证，请勿泄露或共享设备。

---

## 接口说明

`WeiboClient.swift` 与电脑端 Python 版 `weibo.py` 使用同一组微博网页端接口（仅使用账号自己的 Cookie）：

| 用途 | 方法 | 地址 |
| --- | --- | --- |
| 登录校验 | GET | `https://m.weibo.cn/api/config` |
| 关注超话（分页） | GET | `https://m.weibo.cn/api/container/getIndex?containerid=100803_-_followsuper` |
| 签到（优先） | POST | `https://weibo.com/ajax_proxy/chaohua/page/checkin` |
| 签到（备用） | GET | `https://weibo.com/p/aj/general/button` |

两种签到返回均按 `code / msg` 归类为 `success`（成功）、`already`（已签到）、`expired`（登录失效）、`failed`（失败）。

---

## 常见问题

- **Actions 构建失败**：点开失败步骤查看日志。常见原因是苹果/Homebrew 临时网络问题，重新运行即可；若 Swift 编译报错，请带上日志内容反馈修改
- **网页登录后提示「登录状态还没有生效」**：确认已在页面内完成登录；仍失败时改用「粘贴 Cookie」方式（从电脑浏览器复制，发到自己微信/备忘录再粘贴到手机）
- **所有超话都提示失败 / 登录失效**：Cookie 过期，重新添加账号更新 Cookie；若刚更新仍失败，可能是微博接口调整或触发风控，稍后再试
- **自动签到没有准点执行**：受 iOS 后台限制，需打开 App 时补跑，属预期行为
- **想改应用名 / 图标**：应用名在 `Support/Info.plist` 的 `CFBundleDisplayName`；图标替换 `Sources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`（1024×1024、不含透明通道的 PNG）

---

## 免责声明

本项目仅用于个人学习与自用，通过你本人账号的登录态调用微博公开网页接口。请合理设置签到间隔，不要高频请求；因使用本项目导致的账号风险（如风控、限流）由使用者自行承担。
