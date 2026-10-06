# three.js → three-native 迁移覆盖矩阵

对照基准:[threejs-ref](https://github.com/mrdoob/three.js)(three.js **r186**,0.186.0)`src/` 模块清单,逐模块标注迁移状态与差距。

- ✅ 已迁移 · 🟡 部分迁移 · ❌ 未开始
- 「位置」列指 three-native 中的实现包;three.js 的 cameras/materials/textures 在本库按数据层归入 `core` 包,几何生成器与光源独立成包
- 示例资产根:`STEEL_ASSETS_ROOT` 环境变量优先(0.1.3 起,读真实素材的 glb_viewer/map_lightup/shadow_test/textured_plane 四示例),未设/空回退内置默认路径并向 stderr 打一条警告;全部示例清单见 [README.mbt.md](README.mbt.md)
- **每版发布同步刷新本表**(0.1.3 起执行,实现计划 §3.2.5 发版流程纪律);最近刷新:0.1.3(A1–A8、PointerLock、Raycaster、dataURI、A9 透明排序、示例资产环境变量落地后)

| 模块 | 位置 | 状态 | 已迁移 | 差距 |
|---|---|---|---|---|
| math | `math3d` | 🟡 | Vector2/3/4、Matrix3/4、Quaternion、Euler、Color、Box3、Sphere、Plane、Ray、Triangle、Frustum、MathUtils(14/24 类) | 缺 Box2、Matrix2、Cylindrical、Spherical、Line3、SphericalHarmonics3、Interpolant 插值族与 ColorManagement |
| core | `core` | 🟡 | Object3D(层级/世界矩阵/traverse)、Scene、BufferGeometry(位置/法线/UV/索引)、Raycaster(三角求交/Box3 两级预剔除/近远裁剪,公告板与线拓扑不参与) | 缺 EventDispatcher、Layers、Clock/Timer、RenderTarget 族、Uniform(s)Group、Interleaved/Instanced buffer 族与 BufferAttribute 的 typed-array 视图 |
| cameras | `core` | 🟡 | PerspectiveCamera、OrthographicCamera(投影按 WebGPU 深度域 z∈[0,1]) | 缺 ArrayCamera、CubeCamera、StereoCamera 与 zoom/view offset 参数 |
| lights | `lights` | 🟡 | Ambient/Directional/Hemisphere/Point/Spot 五种光源数据层;已接入渲染管线(Lambert/Phong WGSL 光照+雾)与方向光阴影贴图(深度 pass+比较采样) | 缺 RectAreaLight、LightProbe 与其余光源的 Shadow 类;仅方向光投影阴影(无点光/聚光阴影) |
| materials | `core` | 🟡 | Basic/Lambert/Phong + LineBasic/Sprite/Particle 六种材质数据层;transparent/opacity/blending(No/Normal/Additive)/depth_write/depth_test 字段与 effective_blending(A9,默认值对齐 r186) | 缺 Standard/Physical/Toon/Matcap/Normal/Depth/Shader 等十余种;无 side 双面渲染字段(PBR 经 glTF 降级为 Lambert/Phong) |
| geometries | `core` + `geometries` | 🟡 | Box、Plane(core);Sphere、Cylinder、Cone、Circle、Torus(geometries 包),7/22 | 缺 Capsule、Polyhedron 族(四面/八面/十二面/二十面)、Ring、Lathe、Shape/Extrude、TorusKnot、Tube、Edges、Wireframe |
| textures | `core` | 🟡 | Texture 数据层:环绕/过滤/色彩空间枚举、UV 平铺与偏移;RGBA8 图像源+CPU 盒式滤波 mip 链+GPU 上传采样,运行时 set_rgba 动态更新 | 缺 DataTexture/CubeTexture/CompressedTexture/CanvasTexture 等具体纹理类、KTX2/Basis 压缩格式与 GPU 侧 mipmap 生成 |
| loaders | `loaders` | 🟡 | GLB(glTF 2.0:节点层级/Mesh/PBR→Phong 降级/贴图;内嵌 bufferView 与 dataURI `data:image/png;base64,`/`jpeg` 双路)、OBJ 解析、PNG/JPEG 图像解码、PNG16 灰度高程图 | 缺 FileLoader 统一抽象与外部 http/相对路径引用、DRACO/KTX2/meshopt 扩展、动画与蒙皮数据、MTL 材质库 |
| renderers | `renderers` | 🟡 | WebGPURenderer(X11 Xlib / Win32 HWND 接入):五族管线(basic/lit/sprite/line_strip/line_list)×混合×深度状态惰性变体、两遍制绘制(不透明桶视深升序 F2B、透明桶视深降序 B2F,A9)、光照+雾(lit 管线)、方向光阴影、线条、公告板精灵/粒子、纹理采样+mip、逐 mesh GPU 资源缓存、resize | 缺 render target 与后处理、多材质 mesh(多 primitive 分发)、instancing;WebGLRenderer 与 webxr 不在迁移范围 |
| extras | `controls` | 🟡 | OrbitControls(球坐标 rotate/zoom/update,three.js Spherical 同式)、Chase 追逐相机 | 缺 Earcut 三角剖分、curves 曲线族、PMREMGenerator 与其余 Controls 族 |

## 对照清单外的上游模块

three.js `src/` 还有以下模块,不在上表十个对照项内,状态一并记录:

| 模块 | 状态 | 说明 |
|---|---|---|
| scenes | 🟡 | Scene 与 Fog(线性)/FogExp2 已迁(core 包) |
| objects | 🟡 | Mesh/Line/LineSegments/Points(粒子)/Sprite 已迁(core 包);Group 语义由 Object3D 层级直接承担,InstancedMesh/骨骼蒙皮(Skeleton/SkinnedMesh)未迁 |
| animation | ❌ | AnimationMixer/AnimationClip/关键帧轨道全缺(glTF 动画轨道不读) |
| helpers | ❌ | 坐标轴/网格等辅助显示对象未迁 |
| nodes | ❌ | TSL 节点材质体系未迁(远期评估) |
| audio | ❌ | 位置音频未迁,依赖宿主应用的音频方案 |
| constants | 🟡 | 常数以枚举形式随对应模块迁移(如 Wrapping/TextureFilter/ColorSpace/Blending),未集中成模块 |
