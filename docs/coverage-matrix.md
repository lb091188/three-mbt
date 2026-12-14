# three.js → three-native 迁移覆盖矩阵

对照基准:[threejs-ref](https://github.com/mrdoob/three.js)(three.js **r186**,0.186.0)`src/` 模块清单,逐模块标注迁移状态与差距。

- ✅ 已迁移 · 🟡 部分迁移 · ❌ 未开始
- 「位置」列指 three-native 中的实现包;three.js 的 cameras/materials/textures 在本库按数据层归入 `core` 包,几何生成器与光源独立成包,extras(earcut/曲线族/Shape 等)与 helpers 亦各自成包
- 示例资产根:`STEEL_ASSETS_ROOT` 环境变量优先(0.1.3 起,读真实素材的 glb_viewer/map_lightup/shadow_test/textured_plane 四示例),未设/空回退内置默认路径并向 stderr 打一条警告;全部示例清单见 [README.mbt.md](README.mbt.md)
- **每版发布同步刷新本表**(0.1.3 起执行,实现计划 §3.2.5 发版流程纪律);最近刷新:2026-10-07(阶段 1「纯 CPU 直译收尾」全量落地后;基线=moon test --target native 全仓 480/480 全绿、moon check 0 错误/104 警告,见文末环境注记)

| 模块 | 位置 | 状态 | 已迁移 | 差距 |
|---|---|---|---|---|
| math | `math3d` | 🟡 | Vector2/3/4、Matrix3/4、Quaternion、Euler、Color、Box2、Box3、Sphere、Plane、Ray、Triangle、Frustum、Spherical、Cylindrical、Line3、SphericalHarmonics3、ColorManagement(纯函数化,工作空间 LinearSRGB)、MathUtils——上游 src/math 顶层 24 件中已迁 21(21/24) | 缺 Matrix2、FrustumArray、Interpolant 基类与 interpolants/ 五插值器(Bezier/Cubic/Discrete/Linear/QuaternionLinear,唯一消费者 animation 未迁,随穿插线);存量类仍是方法级子集(Vector3/Matrix4/Color 等方法面按消费方逐个补) |
| core | `core` | 🟡 | Object3D(层级/世界矩阵/traverse+API 面补全:lookAt/rotate·translate 家族/applyMatrix4/getWorldDirection/localToWorld·worldToLocal/clone·copy/getObjectBy*/traverseVisible/traverseAncestors 与 up/layers/user_data/castShadow/receiveShadow/frustumCulled/renderOrder 字段)、Scene、Layers(32 位掩码)、Clock/Timer(时间源可注入)、EventDispatcher(最小组合式事件总线)、BufferGeometry(固定五通道+applyMatrix4/rotate·translate·scale/center/toNonIndexed/merge/groups/drawRange/morph 槽/包围盒球缓存+box/plane 分段构造)、BufferAttribute 通用化(count/get·set 家族/copyAt/applyMatrix3·4/applyNormalMatrix/transformDirection/needsUpdate;九 typed-array 便捷类收敛为参数化构造)、Raycaster(三角 watertight 求交+Box3 两级预剔除+近远裁剪+layers 门+intersect_line 条带/线段阈值+intersect_billboard 粒子/精灵+drawRange 遍历+包围球缓存快筛)、Sprite(r186 transformVertex 锚点口径) | 缺 RenderTarget 族、Uniform(s)Group(节点栈 T1 消费)、Interleaved/Instanced buffer 族、BufferAttribute 的 typed-array 元素类型承载(Array[Double] F32 模拟)与 updateRanges 族;morphAttributes/line_distances 为纯数据面,渲染消费留后续阶段 |
| cameras | `core` | 🟡 | PerspectiveCamera、OrthographicCamera(投影按 WebGPU 深度域 z∈[0,1];zoom、view 子结构+setViewOffset/clearViewOffset、projection_matrix_inverse、get_world_direction、Ortho lookAt/viewMatrix)+StereoCamera(off-axis 双目纯矩阵,缓存七项比对)+ArrayCamera(数据层) | 缺 CubeCamera(RenderTarget 依赖链,阶段 2)与 film/focalLength 族;渲染器仍只收单 PerspectiveCamera——ArrayCamera 逐子相机 viewport 消费、正交相机管线接入留阶段 2/T3(口径记档) |
| lights | `lights` | 🟡 | Ambient/Directional/Hemisphere/Point/Spot 五种光源数据层;已接入渲染管线(Lambert/Phong WGSL 光照+雾)与方向光阴影贴图(深度 pass+比较采样);LightShadow 族数据层(LightShadow 单 struct+kind+Directional/Spot/Point 三薄层:bias/normalBias/radius/mapSize/updateMatrices 纯矩阵直译) | LightShadow 渲染器接线仍缺(深度纹理、点光 cube 六面、shader 集成留阶段 2/T3);RectAreaLight、LightProbe 未迁;core/scene.mbt 旧 ShadowCamera 六参数结构与新族并存,切换归阶段 2(记档) |
| materials | `core` | 🟡 | Basic/Lambert/Phong + LineBasic/Sprite/Particle 六种材质数据层;transparent/opacity/blending(No/Normal/Additive)/depth_write/depth_test 字段与 effective_blending(A9,默认值对齐 r186) | 缺 Standard/Physical/Toon/Matcap/Normal/Depth/Shader 等十余种;无 side 双面渲染字段(PBR 经 glTF 降级为 Lambert/Phong) |
| geometries | `core` + `geometries` | ✅ | 22/22 全部生成器:core Box/Plane(+segments 分段构造,另自研 heightfield);geometries 包 Sphere、Cylinder、Cone、Circle、Torus,Polyhedron 基座+四薄壳(Tetrahedron/Octahedron/Dodecahedron/Icosahedron),Ring、Lathe、Capsule、TorusKnot、Edges、Wireframe、ShapeGeometry、ExtrudeGeometry、TubeGeometry | 生成器层面全覆盖(上游 src/geometries 22 文件中 Geometries.js 为 barrel,不单列);偏差记档:ShapeGeometry 仅单 shape 入口(多 shape 分材质组待 groups 渲染消费)、ExtrudeGeometry 的自定义 UVGenerator 面未迁 |
| textures | `core` | 🟡 | Texture 数据层:环绕/过滤/色彩空间枚举、UV 平铺/偏移+rotation/center 变换矩阵(uv_transform_matrix,数据层)、channel/flipY/flipped_from_rgba 行序翻转辅助;TextureSource 独立化(version 自动失效;GPU 侧缓存项记 version 快照,不一致自动重上传全 mip 链);DataTexture+TextureDataFormat(RGBA8/RG8/R8/R32Float)与 to_wgpu_format 纯映射;RGBA8 图像源+CPU 盒式 mip 链+GPU 上传采样,set_rgba 动态更新 | GPU 侧仍 RGBA8 单一通道承载(DataTexture 格式映射已落数据层,上传接线阶段 2);WGSL uv 旋转消费(阶段 2 与 defines 模板同沟);CubeTexture/Compressed/Depth/FramebufferTexture 族与 GPU mipmap 未迁(阶段 2/5) |
| loaders | `loaders` | 🟡 | 框架层四件(纯逻辑,wasm 友好):LoadingManager(计数状态机+onLoad/onProgress/onError/onStart 回调+url_modifier)、Cache、LoaderUtils、Loader 基座;native-only 子包 `loaders/file_io`:libc 直绑文件 IO(read/write/exists/size/remove)+FileLoader(同步语义,manager/Cache 接线)+ImageLoader(读盘→PNG/JPEG/BMP 解码→from_rgba)+TextureLoader 薄糖+load_glb_from_file 路径入口;既有 GLB(glTF 2.0:节点层级/Mesh/PBR→Phong 降级/贴图,bufferView 与 dataURI 双路)、OBJ 解析、PNG/JPEG 解码、PNG16 高程 | JSON 序列化族(裁剪既定口径)、异步 FileLoader(进度/abort/并发去重,阶段 2 按需)、MTL/DRACO/KTX2/meshopt、CubeTextureLoader、动画与蒙皮数据未迁 |
| renderers | `renderers` | 🟡 | WebGPURenderer(X11 Xlib / Win32 HWND 接入):五族管线(basic/lit/sprite/line_strip/line_list)×混合×深度状态惰性变体、两遍制绘制(不透明桶视深升序 F2B、透明桶视深降序 B2F,A9)、光照+雾(lit 管线)、方向光阴影、线条、公告板精灵/粒子、纹理采样+mip、逐 mesh GPU 资源缓存、resize | 缺 render target 与后处理、多材质 mesh(多 primitive 分发)、instancing;WebGLRenderer 与 webxr 不在迁移范围 |
| extras | `extras` + `controls` | 🟡 | extras 包(纯 CPU 零渲染依赖):earcut(mapbox v3.0.2 全量直译+稳定归并排序)、ShapeUtils、Curve2/Curve3 双 trait(弧长表/getPointAt/切向/Frenet 标架)与曲线族 10 类(LineCurve·LineCurve3/Quadratic·CubicBezierCurve(2D/3D)/SplineCurve/CatmullRomCurve3/EllipseCurve/ArcCurve)、Interpolations、DataUtils(半精度编解码查表直译)、CurvePath/Path/Shape/ShapePath;controls 包:OrbitControls、Chase 追逐相机 | 缺 PMREMGenerator(阶段 5 按 WebGPU 语义重实现)、Controls 基类与其余 Controls 族、TextureUtils;CurvePath 的异构曲线集合以封闭枚举 Curve2Ref 承载(新 2D 曲线进枚举即可,记档) |

## 对照清单外的上游模块

three.js `src/` 还有以下模块,不在上表十个对照项内,状态一并记录:

| 模块 | 状态 | 说明 |
|---|---|---|
| scenes | 🟡 | Scene 与 Fog(线性)/FogExp2 已迁(core 包) |
| objects | 🟡 | Mesh/Line/LineSegments/LineLoop(闭合段物化为 strip 末段顶点)/Points(粒子)/Sprite/LOD 与 computeLineDistances(line_distances 通道)已迁(core 包);Group 语义由 Object3D 层级直接承担;InstancedMesh/骨骼蒙皮(Skeleton/SkinnedMesh)/BatchedMesh 未迁;LineDashedMaterial 对 line_distances 的着色消费留阶段 2 |
| animation | ❌ | AnimationMixer/AnimationClip/关键帧轨道全缺(glTF 动画轨道不读) |
| helpers | 🟡 | 12/13 已迁(helpers 包,走既有 Line/Mesh 管线):Axes/Grid/PolarGrid/Arrow/Box(BoxHelper+Box3Helper 同文件)/Plane/Camera/DirectionalLight/HemisphereLight/PointLight/SpotLight 共 11 文件 12 类;缺 SkeletonHelper(前置蒙皮栈,随穿插线) |
| nodes | ❌ | TSL 节点材质体系未迁(远期评估) |
| audio | ❌ | 位置音频未迁,依赖宿主应用的音频方案 |
| constants | 🟡 | 常数以枚举形式随对应模块迁移(如 Wrapping/TextureFilter/ColorSpace/Blending),未集中成模块 |

## 环境注记(2026-10-07,阶段 1 收官记档)

- **moonbitlang/core 工具链升级适配**:上游 core 移除 eprintln(→println)、exact_view 更名 view 等,仓内已随批机械修复(loaders/obj.mbt 与 examples 四示例);后续工具链升级留意同类漂移。
- **.mooncakes/moonbitlang/async 本地补丁**:async 0.22.4 因同因 eprintln 失配打了本地缓存补丁(gitignored 不入库),跨机拉仓需环境对齐。
- **全仓 wasm/wasm-gc 预存失败**:依赖 wgpu_mbt 的 extern "C" 在 wasm 后端不支持,全仓 wasm 目标编译失败为基线预存项(与各批无关);math3d/core/lights/geometries/extras/helpers/loaders 等纯逻辑包 native+wasm-gc 双后端全绿。
- **警告基线记档**:moon check 全仓 0 错误;旧记档「124 警告」为缓存态跨 target 计数,现势 fresh 全量计数 **104**(逐文件核对零新增,均为未触碰文件的预存项),以 104 为新基线。
