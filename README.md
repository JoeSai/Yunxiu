<div align="center">

# 云岫长歌

乘鹤穿行于山水之间，或到云汀渡走街过桥、进店问茶。

A Chinese fantasy exploration demo built in Godot. Ride a crane over the lake or explore a riverside village on foot.

**Godot 4.7.2**　·　**HD-2D**　·　**MIT**

[![云岫长歌实况，点击观看有声视频](https://me.ailike.fun/content-assets/products/yunxiu/preview-v11.webp)](https://me.ailike.fun/products/yunxiu?utm_source=github&utm_medium=referral&utm_campaign=yunxiu&utm_content=readme_image)

[有声实况](https://me.ailike.fun/products/yunxiu?utm_source=github&utm_medium=referral&utm_campaign=yunxiu&utm_content=readme_video)　·　[下载工程](https://github.com/JoeSai/Yunxiu/releases/latest)　·　[代码侦探](https://space.bilibili.com/3632316677098199)　·　[知识库](https://me.ailike.fun/?utm_source=github&utm_medium=referral&utm_campaign=yunxiu&utm_content=readme_home)

</div>

## 运行

用 Godot 4.7.2 标准版导入 `project.godot`，等待首次资源导入完成后按 **F5**。使用 Forward+ 渲染，无需插件或在线服务。

这是一个国风探索原型。飞行与村落从主菜单分别进入，暂不支持直接降落进村或存档。

| 场景 | 操作 |
| --- | --- |
| 御鹤飞行 | W / S 前后，A / D 转向，空格上升，Q 下降，Shift 加速，H 切换提示 |
| 漫步云汀渡 | WASD 移动，Shift 跑步，空格跳跃，E 交谈，V 切换视角 |
| 通用 | 鼠标拖动调整视角，滚轮调距离，R 复位，Esc 关闭对话或返回菜单 |

## 工程导航

| 模块 | 入口 |
| --- | --- |
| 场景与环境 | [Flight.gd](Flight.gd) 和 [Landing.gd](Landing.gd) 共用 [Horizon.gd](Horizon.gd)，分别控制空中、河岸和室内的环境声。 |
| 乘鹤飞行 | [Pilot.gd](flight/Pilot.gd) 管理转向、避障、跟拍和水面尾迹。人物和仙鹤各播一套动画，共用鞋底与鹤背的接触点。 |
| 地面移动 | [Walker.gd](Walker.gd) 控制移动，[EightWalk.gd](landing/EightWalk.gd) 根据镜头和位移选择八方向动画。 |
| 村民互动 | [村民配置](landing/life/manifest.json) 存放角色资料与台词。[VillageLife.gd](landing/VillageLife.gd) 管理摊贩、掌柜和货郎，[Herbalist.gd](landing/Herbalist.gd) 管理药师。 |

飞行避障使用预计算的 `flight/clearance.bin`，修改地形或建筑后需要更新高度表。`hero.bin` 和 `crane.bin` 按帧存放 PNG，每帧前有 4 字节小端长度。

导出时选择所有资源，在非资源文件包含过滤器中填写 `*.bin,*.json,*.dat`。

## 许可

代码和作者有权授权的原创素材采用 [MIT 许可证](LICENSE)。分发时请保留版权声明与许可全文，第三方资源遵循各自许可。
