// three.js 材质迁移:Basic(纯色)与受光照的 Lambert/Phong;
// A8 补公告板精灵(kind 3)与粒子(kind 4)两个透明材质标签;
// A7 补线基础材质 LineBasic(kind 5,避让 A8 占用的 3/4);
// A9 补透明合成控制面:transparent/blending/depth_write/depth_test
// (语义对齐 r186 Material,默认值同 Material 基类;Sprite/Particle
// 按各自材质类默认覆盖)。

///|
/// 混合模式(three.js material.blending;枚举序与 r186 常量数值同:
/// NoBlending=0、NormalBlending=1、AdditiveBlending=2)
pub(all) enum Blending {
  NoBlending
  NormalBlending
  AdditiveBlending
}

///|
/// 材质(Basic/LineBasic 不受光照;Lambert/Phong 参与光照;Sprite/Particle 走
/// 公告板透明管线,渲染层按 kind 分派)
pub(all) struct Material {
  /// 类型标签:0=Basic、1=Lambert、2=Phong、3=Sprite、4=Particle、5=LineBasic
  kind : Int
  /// 主色(漫反射;Sprite/Particle 为着色乘到贴图上)
  mut color : @math3d.Color
  /// 自发光色(仅 Lambert/Phong 生效,Basic 恒为黑)
  mut emissive : @math3d.Color
  /// 高光色(仅 Phong 生效)
  mut specular : @math3d.Color
  /// 高光锐度,越大高光越锐(仅 Phong 生效)
  mut shininess : Double
  /// 漫反射贴图(three.js map;None = 纯色。lit 管线采样乘进主色,
  /// 无贴图时渲染层绑 1×1 白纹理保持同一管线)
  mut map : Texture?
  /// 顶点色开关(three.js vertexColors;几何 colors 属性存在时乘进主色)
  mut vertex_colors : Bool
  /// 是否受场景雾影响(three.js material.fog,默认 true;天空穹关)
  mut fog : Bool
  /// 透明开关(three.js material.transparent,默认 false;true 时节点进
  /// 透明桶按视深降序绘制,渲染层按 blending 建混合管线变体)
  mut transparent : Bool
  /// 混合模式(three.js material.blending,默认 Normal;transparent=false
  /// 且 Normal 时无混合 —— r186 WebGLState.setMaterial 同式)
  mut blending : Blending
  /// 深度写入(three.js material.depthWrite,默认 true)
  mut depth_write : Bool
  /// 深度测试(three.js material.depthTest,默认 true;false 时渲染层
  /// 一并不写深 —— GL 关深度测试后 depthMask 不再生效的同语义)
  mut depth_test : Bool
  /// 不透明度(three.js material.opacity,0..1;输出片元 alpha 与贴图
  /// alpha 相乘,是否混合由 transparent/blending 决定)
  mut opacity : Double
  /// 精灵锚点(three.js SpriteMaterial.center,0..1;默认 (0.5,0.5)=几何中心
  /// 对齐节点位置,(0,0)=左下角对齐。仅 kind=3 消费)
  mut center : @math3d.Vector2
  /// 精灵屏面内旋转(弧度,three.js SpriteMaterial.rotation;仅 kind=3
  /// 消费,着色器侧对四角偏移旋转)
  mut rotation : Double
}

///|
/// Basic 材质(不受光照的纯色)
pub fn Material::basic(color : @math3d.Color) -> Material {
  {
    kind: 0,
    color,
    emissive: @math3d.Color::black(),
    specular: @math3d.Color::black(),
    shininess: 30.0,
    map: None,
    vertex_colors: false,
    fog: true,
    transparent: false,
    blending: NormalBlending,
    depth_write: true,
    depth_test: true,
    opacity: 1.0,
    center: @math3d.Vector2::new(0.5, 0.5),
    rotation: 0.0,
  }
}

///|
/// LineBasic 材质(three.js LineBasicMaterial:线的基础不受光材质;
/// 几何 colors 顶点色存在时乘进主色,与 lit 管线同一顶点色语义)
pub fn Material::line_basic(color : @math3d.Color) -> Material {
  {
    kind: 5,
    color,
    emissive: @math3d.Color::black(),
    specular: @math3d.Color::black(),
    shininess: 30.0,
    map: None,
    vertex_colors: false,
    fog: true,
    transparent: false,
    blending: NormalBlending,
    depth_write: true,
    depth_test: true,
    opacity: 1.0,
    center: @math3d.Vector2::new(0.5, 0.5),
    rotation: 0.0,
  }
}

///| Lambert 材质(漫反射受光,无高光;emissive 为自发光色,

///|
/// three.js MeshLambertMaterial 默认 color=白、emissive=黑)
pub fn Material::lambert(
  color : @math3d.Color,
  emissive : @math3d.Color,
) -> Material {
  {
    kind: 1,
    color,
    emissive,
    specular: @math3d.Color::black(),
    shininess: 30.0,
    map: None,
    vertex_colors: false,
    fog: true,
    transparent: false,
    blending: NormalBlending,
    depth_write: true,
    depth_test: true,
    opacity: 1.0,
    center: @math3d.Vector2::new(0.5, 0.5),
    rotation: 0.0,
  }
}

///| Phong 材质(Blinn-Phong 高光;three.js MeshPhongMaterial 默认

///|
/// color=白、specular=#111111、shininess=30、emissive=黑)
pub fn Material::phong(
  color : @math3d.Color,
  specular : @math3d.Color,
  shininess : Double,
  emissive : @math3d.Color,
) -> Material {
  {
    kind: 2,
    color,
    emissive,
    specular,
    shininess,
    map: None,
    vertex_colors: false,
    fog: true,
    transparent: false,
    blending: NormalBlending,
    depth_write: true,
    depth_test: true,
    opacity: 1.0,
    center: @math3d.Vector2::new(0.5, 0.5),
    rotation: 0.0,
  }
}

///| 精灵材质(kind=3;three.js SpriteMaterial 子集:color/map/opacity/

///|
/// center/rotation。默认值按 r186 SpriteMaterial:transparent=true、
/// depthWrite=false,depthTest 继承 Material 基类=true —— 透明混合、
/// 不写深度、参与深度测试,A8 公告板管线既有行为即此)
pub fn Material::sprite(color : @math3d.Color) -> Material {
  {
    kind: 3,
    color,
    emissive: @math3d.Color::black(),
    specular: @math3d.Color::black(),
    shininess: 30.0,
    map: None,
    vertex_colors: false,
    fog: false,
    transparent: true,
    blending: NormalBlending,
    depth_write: false,
    depth_test: true,
    opacity: 1.0,
    center: @math3d.Vector2::new(0.5, 0.5),
    rotation: 0.0,
  }
}

///| 粒子材质(kind=4;几何位置由粒子系统 CPU 逐帧写入世界空间四角,

///|
/// 渲染同精灵管线。默认值与 sprite 对齐(transparent=true、depth_write=
/// false、depth_test=true):A8 上线行为即公告板透明管线,不回归 —— 与
/// three.js PointsMaterial 默认 transparent=false 的差异为有意保留)
pub fn Material::particle(color : @math3d.Color) -> Material {
  {
    kind: 4,
    color,
    emissive: @math3d.Color::black(),
    specular: @math3d.Color::black(),
    shininess: 30.0,
    map: None,
    vertex_colors: false,
    fog: false,
    transparent: true,
    blending: NormalBlending,
    depth_write: false,
    depth_test: true,
    opacity: 1.0,
    center: @math3d.Vector2::new(0.5, 0.5),
    rotation: 0.0,
  }
}

///|
/// 是否 Basic(对应 three.js isMeshBasicMaterial)
pub fn Material::is_basic(self : Material) -> Bool {
  self.kind == 0
}

///|
/// 是否 LineBasic(对应 three.js isLineBasicMaterial)
pub fn Material::is_line_basic(self : Material) -> Bool {
  self.kind == 5
}

///|
/// 是否 Lambert(对应 three.js isMeshLambertMaterial)
pub fn Material::is_lambert(self : Material) -> Bool {
  self.kind == 1
}

///|
/// 是否 Phong(对应 three.js isMeshPhongMaterial)
pub fn Material::is_phong(self : Material) -> Bool {
  self.kind == 2
}

///|
/// 是否精灵(公告板四边形,kind=3)
pub fn Material::is_sprite(self : Material) -> Bool {
  self.kind == 3
}

///|
/// 是否粒子(CPU 动态几何公告板,kind=4)
pub fn Material::is_particle(self : Material) -> Bool {
  self.kind == 4
}

///|
/// 是否走公告板透明管线(Sprite 与 Particle 共用)
pub fn Material::is_billboard(self : Material) -> Bool {
  self.kind == 3 || self.kind == 4
}

///|
/// 是否受光照(Basic/LineBasic 不受光;Lambert/Phong 受光;Sprite/Particle
/// 自发光不参与光照)
pub fn Material::lit(self : Material) -> Bool {
  self.kind == 1 || self.kind == 2
}

///|
/// 生效混合模式(r186 WebGLState.setMaterial 同式:blending=Normal 且
/// transparent=false → NoBlending,其余原样)—— 渲染层据此刻画
/// blend state 进 pipeline 缓存键
pub fn Material::effective_blending(self : Material) -> Blending {
  match self.blending {
    NormalBlending if !self.transparent => NoBlending
    b => b
  }
}
