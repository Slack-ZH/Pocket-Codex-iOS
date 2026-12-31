# Pocket Codex for iPhone

独立测试客户端，配合 Windows 端 Pocket Codex P2P V2 使用。支持系统相机扫码的 DataScanner 机型，最低部署版本为 iOS 16。

## 获取测试包

在 Actions 的 Build iPhone IPA 中打开成功的构建，下载 PocketCodex-iPhone 并解压。产物是未签名的真机 IPA 和 SHA-256 校验文件。安装前需在本机签名。请勿向仓库或工作流提交 Apple 账号、证书、配对码或聊天数据。

也可以在装有 Xcode 和 iPhoneOS SDK 的 macOS 上运行 `bash build-ios.sh`，或打开工程选择自己的开发团队、唯一的 Bundle Identifier 和真机进行调试。

## 配对与使用

1. 保持电脑上的独立直连窗口运行，使用 App 内的扫码按钮读取自己电脑的二维码。系统相机打开的是浏览器版，两种入口一次只能配对一个。
2. 查看同一条对话的最新回复。网络变化后会尝试重连。无法建立直连时不会自动中转聊天。
3. 电脑端重启后临时地址会改变，需要重新扫码。换机时先在电脑端撤销原配对。

SwiftUI 负责扫码和钥匙串，WebKit 加载包内界面。临时信令连接只交换加密连接信息，聊天与附件走 WebRTC 数据通道。测试版未包含系统推送和原生文件导出。构建通过只表明工程能编译，配对和网络表现需在真机上验证。
