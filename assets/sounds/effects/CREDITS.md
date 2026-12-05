# 动物音效录音

保留原始叫声的音高和节奏。游戏素材对录音做了截取、音量调整和淡入淡出。

| 素材 | 原始录音 | 作者 | 授权 |
| --- | --- | --- | --- |
| 小狗 | [George vuf 1996.ogg](https://commons.wikimedia.org/wiki/File:George_vuf_1996.ogg) | Broadbeer | 公有领域 |
| 小猫 | [Meow of a pleading cat.oga](https://commons.wikimedia.org/wiki/File:Meow_of_a_pleading_cat.oga) | Heismark | 公有领域 |
| 小兔 | [Rabbit oinks and squeaks.wav](https://commons.wikimedia.org/wiki/File:Rabbit_oinks_and_squeaks.wav) | kessir | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

收银机音效截自用户提供的视频开头，处理命令为 `scripts/create_shop_effects.py --register-video <视频>`。

重建动物音效时，将原始文件分别存为 `dog.ogg`、`cat.oga` 和 `rabbit.wav`，用 `scripts/create_shop_effects.py --recordings <目录>` 处理。
