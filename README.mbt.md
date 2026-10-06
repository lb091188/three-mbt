# three-native

**three.js for MoonBit, on WebGPU — 3D scenes embeddable in native desktop apps.**

**基于 WebGPU 的 MoonBit 版 three.js——3D 场景可直接嵌入原生桌面应用。**

- GPU 后端:[wgpu-mbt](https://mooncakes.io/docs/#/Milky2018/wgpu_mbt/)(wgpu-native,链接 Vulkan / Metal / D3D12)
- 桌面集成:[moonbit-libyue](https://github.com/lb091188/moonbit-libyue)(3D 视图与原生控件混排)

## Examples 示例

| Example | What it shows | Command |
|---|---|---|
| [cube3d](examples/cube3d/main.mbt) | yue 窗口中的旋转立方体:场景、相机、渲染器全链路 | `moon run examples/cube3d` |
| [yue_wgpu_window](examples/yue_wgpu_window/main.mbt) | wgpu surface 直接对接 yue 窗口(集成验证用) | `moon run examples/yue_wgpu_window` |
| [lit_cube](examples/lit_cube/main.mbt) | 光照管线:Lambert/Phong 双立方体(方向光+环境光) | `moon run examples/lit_cube` |
| [obj_viewer](examples/obj_viewer/main.mbt) | OBJ 加载器 + 轨道相机(左键拖拽旋转、滚轮缩放) | `moon run examples/obj_viewer` |
| [textured_plane](examples/textured_plane/main.mbt) | A1 纹理管线:草地 JPG 平铺地面 + 无贴图红盒对照 | `moon run examples/textured_plane` |
| [glb_viewer](examples/glb_viewer/main.mbt) | A2 GLB 加载器:真实坦克 bt7.glb 转台展示 | `moon run examples/glb_viewer` |
| [pbr_check](examples/pbr_check/main.mbt) | A3 材质降级:PBR→Lambert/Phong 并排对照 | `moon run examples/pbr_check` |
| [map_lightup](examples/map_lightup/main.mbt) | 里程碑合成:高度图地形+草地纹理+GLB 坦克+半球光/方向光+雾 | `moon run examples/map_lightup` |
| [lines_test](examples/lines_test/main.mbt) | A7 线条管线:网格线/折线/动态顶点局部刷新 | `moon run examples/lines_test` |
| [shadow_test](examples/shadow_test/main.mbt) | A5 方向光阴影:箱堆+坦克,影子贴地扫过 | `moon run examples/shadow_test` |
| [sprite_test](examples/sprite_test/main.mbt) | A8 公告板精灵 + 粒子喷泉 | `moon run examples/sprite_test` |
| [input_test](examples/input_test/main.mbt) | A9 输入泵+相机控制器:WASD 移动/拖拽/滚轮 | `moon run examples/input_test` |
| [raycast_test](examples/raycast_test/main.mbt) | A12 射线拾取:点击命中高亮+距离遥测(左键点击/拖拽环绕,ESC 退出) | `moon run examples/raycast_test` |
| [blend_test](examples/blend_test/main.mbt) | A9 透明排序+混合状态:不透明 F2B→透明 B2F,加法混合,depthWrite=false 不挖深(BLEND_TEST_MAX_FRAMES) | `moon run examples/blend_test` |
| [input_diag](examples/input_diag/main.mbt) | wgpu 渲染×GTK 事件层进诊断(INPUT_DIAG_MODE 三模式) | `moon run examples/input_diag` |
| [window_host](examples/window_host/main.mbt) | 宿主无关性:非 yue 窗口栈(wzzc-dev/window)零改动接入 | `moon run examples/window_host` |
| [cube3d_win](examples/cube3d_win/main.mbt) | Windows 端到端:整窗 HWND → D3D12 surface | `moon run examples/cube3d_win`(Windows) |
| [x11_overlay_probe](examples/x11_overlay_probe/main.mbt) | 实验存档:原生控件能否叠在 wgpu surface 上方(反证) | `moon run examples/x11_overlay_probe` |
| [ai_ipc](examples/ai_ipc/main.mbt) | AI 独立进程:async.process spawn + stdio JSON-L | `moon run examples/ai_ipc`(Windows 验证) |
| [yue_async_int](examples/yue_async_int/main.mbt) | async 事件循环嵌 yue 主循环 | `moon run examples/yue_async_int`(Windows 验证) |

从 steel-front 主仓读真实素材的四个示例(glb_viewer / map_lightup / shadow_test / textured_plane)资产根读环境变量 `STEEL_ASSETS_ROOT`,未设时回退内置默认路径并向 stderr 打一条警告。
