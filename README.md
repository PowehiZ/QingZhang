# 轻账 · QingZhang

[![Build 轻账 IPA](https://github.com/PowehiZ/QingZhang/actions/workflows/build.yml/badge.svg)](https://github.com/PowehiZ/QingZhang/actions/workflows/build.yml)

一个只给自己用的 iOS 记账 App：**纯本地、零账号、零网络请求**，按 iOS 26/27 的液态玻璃质感设计。

- 最低系统：iOS 26.0（iPhone）
- 构建 SDK：iOS 27.1 / Xcode 27.1（GitHub Actions `xcode-27`）
- 包名：`com.powehiz.qingzhang`
- 仓库：https://github.com/PowehiZ/QingZhang

## 功能

| 模块 | 内容 |
| --- | --- |
| 明细 | 点月份打开日历可跳月或选某一天只看当天；日历里直接显示每天支出/收入；按天分组、搜索、左滑、编辑 |
| 记一笔 | 自带数字键盘、支出/收入/转账、分类九宫格、账户、日期时间、备注 |
| 统计 | 本月收支总览、每日柱状趋势、分类环形占比与排行 |
| 预算 | 每月总预算 + 分类预算，环形进度、超支标红 |
| 外观 | 跟随系统 / 浅色 / 深色 三种模式，即时切换 |
| 导入 | CSV 账单导入（微信、支付宝、本 App 导出格式），按商户/备注关键词自动匹配分类 |
| 小组件 | 桌面小组件展示本月支出、结余与预算进度（需要 App Group 权限，见下文） |
| 设置 | 账本名、分类管理、账户管理、面容 ID 锁、CSV 导出、JSON 备份/恢复、清空流水 |
| 关于 | 版本指纹（版本 · build · commit run），对应 CI 构建记录 |

金额一律以「分」为单位的 `Int64` 存储，避免浮点误差；所有汇总逻辑在 `LedgerMath` 里是纯函数，有单元测试覆盖。

## 桌面小组件说明

小组件（`QingZhangWidget.appex`）通过 App Group `group.com.powehiz.qingzhang` 读取 App 写出的月度摘要快照。

- 用**付费开发者账号**签名并启用 App Groups 后，组件会显示本月支出、收入、结余和预算环；
- 用**免费 Apple ID** 自签时，iOS 不授予 App Group，组件会退化成「打开 App 同步本月账目」的入口，App 内「设置 → 关于」也会显示「需要 App Group 权限」。


## 截图

截图由 CI 在 iPhone 17 模拟器里真实启动 App 后拍摄，随每次构建发布。

| 明细 | 统计 | 预算 |
| --- | --- | --- |
| ![明细](https://github.com/PowehiZ/QingZhang/releases/download/qingzhang-nightly/01-records.png) | ![统计](https://github.com/PowehiZ/QingZhang/releases/download/qingzhang-nightly/02-stats.png) | ![预算](https://github.com/PowehiZ/QingZhang/releases/download/qingzhang-nightly/03-budget.png) |

| 记一笔 | 设置 | 深色模式 |
| --- | --- | --- |
| ![记一笔](https://github.com/PowehiZ/QingZhang/releases/download/qingzhang-nightly/05-add.png) | ![设置](https://github.com/PowehiZ/QingZhang/releases/download/qingzhang-nightly/04-settings.png) | ![深色](https://github.com/PowehiZ/QingZhang/releases/download/qingzhang-nightly/06-dark.png) |

点月份弹出的日历，可以直接跳月或选某一天：

![日历](https://github.com/PowehiZ/QingZhang/releases/download/qingzhang-nightly/07-calendar.png)

## 安装（免开发者账号）

CI 产出的是**未签名 IPA**，需要自己签一次名：

1. Windows 上用 [Sideloadly](https://sideloadly.io/)，或 iPhone 上用 AltStore / SideStore；
2. 登录任意免费 Apple ID，Sideloadly 会自动重签并安装；
3. 首次安装后到 **设置 → 通用 → VPN 与设备管理** 信任证书，并在 **设置 → 隐私与安全性 → 开发者模式** 打开开发者模式；
4. 免费证书 **7 天**过期，到期用同一个 IPA 覆盖重装即可，数据不丢（数据存在 App 沙盒里）。

下载地址（公开直链，不需要登录）：

```
https://github.com/PowehiZ/QingZhang/releases/download/qingzhang-nightly/QingZhang.ipa
```

> TrollStore 不支持 iOS 27；想一年一签需要 $99 开发者证书。

## 构建

不需要 Mac：推到 `main` 分支，GitHub Actions 在 `xcode-27` 机器上完成全部步骤。

```
project.yml                   # XcodeGen 工程定义（.xcodeproj 由 CI 生成，不进仓库）
.github/workflows/build.yml   # 测试 → 模拟器截图 → 归档 → fakesign → 发 release
```

流水线步骤：

1. `xcodegen generate` 生成 `QingZhang.xcodeproj`；
2. `xcodebuild test` 在 iPhone 17 模拟器跑单元测试；
3. 启动模拟器逐个 Tab 截图（含深色模式），随 IPA 一起发布到 release；
4. `xcodebuild archive`（未签名、arm64）；
5. Ubuntu job 用 `ldid -S` fakesign 并压成 `Payload/QingZhang.ipa`；
6. 发布到 `qingzhang-nightly` release，失败时也会上传 `build.log` 方便排查。

## 目录

```
Sources/
  App/            入口、Tab 容器、锁屏
  Core/           模型、金额、汇总、存储、CSV、账单导入、种子数据
  Design/         主题、玻璃卡片、通用组件
  Features/       明细 / 记一笔 / 统计 / 预算 / 设置
Shared/           App 与小组件共用的金额格式化、App Group 快照
Widget/           WidgetKit 桌面小组件
Tests/            金额、汇总、预算、CSV、账单导入、落盘、编解码
Resources/        Asset Catalog、entitlements
tools/            图标生成、Swift 语法检查、IPA 校验
```

## 数据与隐私

- 数据写在 App 沙盒 `Application Support/QingZhang/ledger.json`，原子写入；
- 无网络权限、无第三方 SDK、无统计埋点；
- 面容 ID 只走 `LocalAuthentication` 的本地校验，不上传任何东西；
- 换机/重装前请在设置里导出 JSON 备份。

## 已知限制

- 单币种（¥），不做多账本、不做 iCloud 同步（免费签名用不了 CloudKit）；
- 预算按月重复，不支持逐月单独设置；
- 桌面的数据型小组件依赖 App Group，免费自签下只显示入口；
- 未上架 App Store，IPA 需要自行签名。
