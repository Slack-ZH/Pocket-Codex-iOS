# 从手机启用 iPhone 构建

此入口供仓库维护者首次配置使用。已经启用时，直接到 [Actions](https://github.com/Slack-ZH/Pocket-Codex-iOS/actions) 查看构建。

[在 GitHub 中预填构建文件](https://github.com/Slack-ZH/Pocket-Codex-iOS/new/main?filename=.github%2Fworkflows%2Fios.yml&value=name%3A%20Build%20iPhone%20IPA%0Aon%3A%0A%20%20workflow_dispatch%3A%0A%20%20push%3A%0A%20%20%20%20branches%3A%20%5Bmain%5D%0A%20%20%20%20paths%3A%0A%20%20%20%20%20%20-%20Pocket.swift%0A%20%20%20%20%20%20-%20PocketCodex.xcodeproj%2F%2A%2A%0A%20%20%20%20%20%20-%20Mobile.html%0A%20%20%20%20%20%20-%20Assets.xcassets%2F%2A%2A%0A%20%20%20%20%20%20-%20build-ios.sh%0A%20%20%20%20%20%20-%20.github%2Fworkflows%2Fios.yml%0Apermissions%3A%0A%20%20contents%3A%20read%0Aconcurrency%3A%0A%20%20group%3A%20iphone-build%0A%20%20cancel-in-progress%3A%20true%0Ajobs%3A%0A%20%20build%3A%0A%20%20%20%20runs-on%3A%20macos-15%0A%20%20%20%20timeout-minutes%3A%2015%0A%20%20%20%20steps%3A%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fcheckout%403d3c42e5aac5ba805825da76410c181273ba90b1%20%23%20v7.0.1%0A%20%20%20%20%20%20%20%20with%3A%0A%20%20%20%20%20%20%20%20%20%20persist-credentials%3A%20false%0A%20%20%20%20%20%20-%20name%3A%20Build%20and%20verify%20unsigned%20device%20IPA%0A%20%20%20%20%20%20%20%20run%3A%20bash%20build-ios.sh%0A%20%20%20%20%20%20-%20uses%3A%20actions%2Fupload-artifact%40cf430e030ddbb5b0abf93d22962f4752f3646cd9%20%23%20v7.0.2%0A%20%20%20%20%20%20%20%20with%3A%0A%20%20%20%20%20%20%20%20%20%20name%3A%20PocketCodex-iPhone%0A%20%20%20%20%20%20%20%20%20%20path%3A%20%7C%0A%20%20%20%20%20%20%20%20%20%20%20%20build%2FPocketCodex.ipa%0A%20%20%20%20%20%20%20%20%20%20%20%20build%2FPocketCodex.ipa.sha256%0A%20%20%20%20%20%20%20%20%20%20if-no-files-found%3A%20error%0A%20%20%20%20%20%20%20%20%20%20retention-days%3A%207%0A)

请核对目标仓库和主分支，文件路径为 **.github/workflows/ios.yml**。预览下方内容，确认一致后点 **Commit changes**，提交到 main。若出现 Fork 或新建分支提示，请先核对是否拥有仓库写入权限。不要在此文件中填写账号、证书或其他密钥。

如果手机未自动填入内容，可使用以下代码块的复制按钮。

~~~yaml
name: Build iPhone IPA
on:
  workflow_dispatch:
  push:
    branches: [main]
    paths:
      - Pocket.swift
      - PocketCodex.xcodeproj/**
      - Mobile.html
      - Assets.xcassets/**
      - build-ios.sh
      - .github/workflows/ios.yml
permissions:
  contents: read
concurrency:
  group: iphone-build
  cancel-in-progress: true
jobs:
  build:
    runs-on: macos-15
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - name: Build and verify unsigned device IPA
        run: bash build-ios.sh
      - uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
        with:
          name: PocketCodex-iPhone
          path: |
            build/PocketCodex.ipa
            build/PocketCodex.ipa.sha256
          if-no-files-found: error
          retention-days: 7

~~~