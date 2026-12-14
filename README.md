# 微信液态玻璃 0.1.1 · 微信 8.0.81

实验版，最低部署目标 iOS 15。iOS 16.5 使用 UIKit 模糊材质和高光边缘。使用 iOS 26 或更新 SDK 构建且系统支持时，输入区与个人页卡片使用原生 UIGlassEffect。标准导航栏和 Tab 使用 UIKit 的栏材质。开启降低透明度后重新打开微信使用实色。

仅处理 com.tencent.xin 的 8.0.81 版本。聊天输入区、我的页面表格按控制器类名及可见控件识别。自绘控件或非标准底栏可能保持原样。未完成微信真机验收。

## 构建和安装

在 Actions 选择 Build WeChat Liquid Glass，选对应分支运行。也可在 macOS 上安装 Xcode、ldid 和 dpkg，执行 `python3 scripts/build_packages.py`。构建会检验过滤器、包信息、解包路径和两种 Mach-O 架构。Actions 产物含校验和，保留 14 天。

按软件包管理器的环境选一个包。rootless 选 iphoneos-arm64，roothide 选 iphoneos-arm64e。不要同时安装。先备份重要数据，在测试设备验证启动、输入法、返回导航、底栏切换与个人页滚动。如遇异常，停用或卸载后重新打开微信。
