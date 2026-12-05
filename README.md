# 水果小店 · Little Fruit Shop

横竖屏全屏营业。顾客进店后会用英语点单。点水果听单词，点顾客重听订单，拖水果到顾客身上完成交付。六个货架槽位从二十种水果中随机补货。正确交付赚 1 元，交错扣 1 元，最低 0 元。余额保存在本机，重新打开会继续使用。

四套原创英语童声、单词和循环背景音乐随安装包提供。每种水果有三种点单句型，成功和失败各有四句随机反馈，气泡和配音同步。订单以较慢的语速朗读，点水果时，单词会在顾客说完当前订单后播放。点击收银机或成功交付时，收银机会压扁回弹、拨动把手并响一次。成交顾客离场后再播放补货掉落。跑道内点按只触发小动物，顾客仍可接收拖来的水果。应用离线运行。

## 安装与构建

- **联想 Pad**　打开 `dist/fruit-shop-0.2.1.apk` 安装。最低支持 Android 7.0。测试 APK 沿用既有应用 ID 和测试签名，可覆盖升级。

Android 构建使用 Flutter 3.50.2、JDK 17 和 Android SDK 35/36。

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter test integration_test/shop_test.dart -d <设备 ID>
```

Dart 测试覆盖拖对、拖错、拖空、补货、重复交付和旋转。设备集成测试检查全部图片和英语录音，并通过原生 SQLite 存储完成一次交易。

## 网页版

```sh
flutter run -d chrome
./scripts/build_web.sh
python3 -m http.server 8080 --directory build/web
```

用浏览器打开 [http://localhost:8080](http://localhost:8080)，点「开始营业」启用声音。音量开关右侧的按钮可进入或退出全屏，支持情况取决于浏览器。网页版用 IndexedDB 在同一浏览器和站点下保存余额。

将 `build/web/` 的全部内容用 HTTPS 静态托管。部署到子路径时，在构建脚本后传入 `--base-href /子路径/`。首次联网打开并看到「可离线使用」后，可以在同一站点断网重开。离线缓存适用于 HTTPS 和本机 localhost 的发布构建。

网页中文界面使用 [Noto Sans SC](https://github.com/google/fonts/tree/main/ofl/notosanssc) 的字符子集。[字体许可证](assets/fonts/OFL-NotoSansSC.txt)

[原创美术素材和提示词](assets/ART.md) · [Qwen3-TTS](https://github.com/QwenLM/Qwen3-TTS) · [DM Serif Display 许可证](assets/fonts/OFL.txt)

`scripts/create_voices.py` 使用本地 Qwen3-TTS VoiceDesign 和 Base 模型重新生成原创配音。`scripts/create_music.py` 渲染原创循环音乐。两者都将 AAC 资产写入 `assets/sounds/`。

`scripts/slow_reading.py` 从原版 APK 重建慢速录音，`scripts/create_feedback_audio.py` 生成顾客回应，`scripts/create_shop_effects.py` 处理收银机音效和动物录音。[动物录音来源](assets/sounds/effects/CREDITS.md)
