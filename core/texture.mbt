// three.js Texture 迁移:数据层(环绕/过滤采样参数、UV 平铺/偏移/旋转、
// 色彩空间标注、flipY/channel 标志、像素源 version 失效)。
// 图像数据引用(three.js source)、mip 链与上传版本(version/needsUpdate)
// 承载于 TextureSource(r186 Source 独立类语义:version 驱动 GPU 侧
// 自动重上传,renderers/gpu_texture.mbt 消费)。
// 【记档】ColorSpace 与 math3d/color_management.mbt 存在同值双枚举
// (core 侧 No/SRGB/LinearSRGB vs math3d 侧 NoColorSpace/SRGBColorSpace/
// LinearSRGBColorSpace),统一口径属阶段 2 接线批,本批不动。
// 【记档】flipY 属图像解码/上传层消费(本仓 wgpu 管线 UV 原点左上,
// glTF 路径约定 uv 翻转已处理不翻;file_io 贴图路径按 flip_y=true
// 默认翻),flipped_from_rgba 为解码层辅助,上传接线留阶段 2 与
// WGSL uv 消费同沟。
// 【记档】UV 变换矩阵的着色器消费(WGSL uv_tr 扩 rotation/center)
// 留阶段 2 与 defines 模板同沟,本批只落数据面与矩阵出口。

///| 纹理环绕方式(three.js Wrapping 常数,wrap_s/wrap_t 共用同一族)
pub(all) enum Wrapping {
  /// 无限重复(RepeatWrapping=1000)
  Repeat
  /// 边缘像素拉伸到边界(ClampToEdgeWrapping=1001)
  ClampToEdge
  /// 无限重复且逐次镜像(MirroredRepeatWrapping=1002)
  MirroredRepeat
} derive(Debug)

///| 纹理采样过滤器(three.js Filter 常数,mag_filter/min_filter 共用同一族)
pub(all) enum TextureFilter {
  /// 就近采样(NearestFilter=1003)
  Nearest
  /// 就近选 mip 后就近采样(NearestMipmapNearestFilter=1004)
  NearestMipmapNearest
  /// 相邻两个 mip 各自就近采样后加权(NearestMipmapLinearFilter=1005)
  NearestMipmapLinear
  /// 四 texel 加权平均(LinearFilter=1006)
  Linear
  /// 就近选 mip 后线性采样(LinearMipmapNearestFilter=1007)
  LinearMipmapNearest
  /// 相邻两个 mip 各自线性采样后加权(LinearMipmapLinearFilter=1008)
  LinearMipmapLinear
} derive(Debug)

///| 纹理色彩空间标注(three.js 色彩空间字符串常数)
pub(all) enum ColorSpace {
  /// 无色彩空间(NoColorSpace="")
  No
  /// sRGB(SRGBColorSpace="srgb")
  SRGB
  /// 线性 sRGB(LinearSRGBColorSpace="srgb-linear")
  LinearSRGB
} derive(Debug)

pub extend TextureFilter with Debug::{to_repr}

pub extend ColorSpace with Debug::{to_repr}

pub extend Wrapping with Debug::{to_repr}

///| three.js 常数值:Repeat=1000、ClampToEdge=1001、MirroredRepeat=1002
pub fn Wrapping::to_int(self : Wrapping) -> Int {
  match self {
    Repeat => 1000
    ClampToEdge => 1001
    MirroredRepeat => 1002
  }
}

///| three.js 常数值:Nearest=1003 … LinearMipmapLinear=1008
pub fn TextureFilter::to_int(self : TextureFilter) -> Int {
  match self {
    Nearest => 1003
    NearestMipmapNearest => 1004
    NearestMipmapLinear => 1005
    Linear => 1006
    LinearMipmapNearest => 1007
    LinearMipmapLinear => 1008
  }
}

///| three.js 字符串常数:No=""、SRGB="srgb"、LinearSRGB="srgb-linear"
pub fn ColorSpace::to_string(self : ColorSpace) -> String {
  match self {
    No => ""
    SRGB => "srgb"
    LinearSRGB => "srgb-linear"
  }
}

///| 纹理图像源:RGBA8 紧排字节(mips[0] 为全尺寸层,逐级减半到 1×1;
///| 行无 padding —— GPU 上传层负责对齐)。CPU 盒式滤波生成 mip 链,
/// 语义对位 three.js WebGL 的 mipmap(斜视角缩小采样防闪烁)。
///| version 对齐 r186 TextureSource.version:自 0 起计 needsUpdate 置位
///| 次数,数据变更入口(set_data/set_rgba)自动自增;GPU 缓存层以
///| version 快照不一致判定重上传(替代手动失效,两者兼容)。
pub(all) struct TextureSource {
  mut width : Int
  mut height : Int
  /// mip 链:至少 1 层(全尺寸);generate_mip_chain 生成
  mut mips : Array[Bytes]
  /// 数据版本号(r186 Source.version;needsUpdate 置位/数据替换自增)
  mut version : Int
}

///| 从 RGBA8 像素建源(版本 0,对齐 r186 new Source(data) 起始 version=0;
///| 行紧排,长度须为 w*h*4)
pub fn TextureSource::from_rgba(
  width : Int,
  height : Int,
  pixels : Bytes,
) -> TextureSource {
  { width, height, mips: generate_mip_chain(width, height, pixels), version: 0 }
}

///| 重设像素并重建 mip 链,version 自动 +1(r186 变更入口自动失效语义;
///| 同一源对象原地更新,共享引用的 Texture 均可见)
pub fn TextureSource::set_data(
  self : TextureSource,
  width : Int,
  height : Int,
  pixels : Bytes,
) -> Unit {
  self.width = width
  self.height = height
  self.mips = generate_mip_chain(width, height, pixels)
  self.version = self.version + 1
}

///| 置位数据更新标记:version 自增(r186 set needsUpdate(true) 唯一语义;
///| 置 false 无操作不自增)
pub fn TextureSource::needs_update(self : TextureSource) -> Unit {
  self.version = self.version + 1
}

///| 纹理对象 id 计数器(GPU 资源缓存键,对照 Object3D::id 的用途)
let texture_id_counter : Ref[UInt64] = Ref(0UL)

///| 纹理采样与 UV 变换参数(数据层)
pub(all) struct Texture {
  /// 对象 id(构造时分配,GPU 纹理缓存键)
  id : UInt64
  /// U 方向环绕(three.js wrapS)
  mut wrap_s : Wrapping
  /// V 方向环绕(three.js wrapT)
  mut wrap_t : Wrapping
  /// 放大采样:texel 覆盖多于一个像素(three.js magFilter)
  mut mag_filter : TextureFilter
  /// 缩小采样:texel 覆盖不足一个像素(three.js minFilter)
  mut min_filter : TextureFilter
  /// UV 方向重复次数(three.js repeat;某方向 >1 时该方向环绕需为 Repeat/MirroredRepeat)
  mut repeat : @math3d.Vector2
  /// UV 方向偏移(three.js offset,典型范围 0..1)
  mut offset : @math3d.Vector2
  /// UV 旋转中心(three.js center,(0.5,0.5) 为纹理中心,默认 (0,0) 左下)
  mut center : @math3d.Vector2
  /// 绕 center 的旋转角,弧度,正值逆时针(three.js rotation,默认 0)
  mut rotation : Double
  /// 选用的 uv 通道:0=uv、1=uv1、2=uv2、3=uv3(three.js channel,默认 0)
  mut channel : Int
  /// 上传时是否垂直翻转(three.js flipY,默认 true;glTF 路径约定不翻、
  /// 解码层经 flipped_from_rgba 消费,见文件头记档)
  mut flip_y : Bool
  /// 色彩空间标注:含颜色数据的纹理应标 SRGB 或 LinearSRGB(three.js colorSpace)
  mut color_space : ColorSpace
  /// 各向异性采样倍数(three.js texture.anisotropy,默认 1;斜视角地面用 8)
  mut anisotropy : Int
  /// 像素源(None = 仅采样参数占位,渲染层回退 1×1 白纹理;
  /// 源 version 驱动 GPU 侧自动重上传)
  mut source : TextureSource?
}

///| 构造(默认值对齐 three.js Texture 构造器:
/// wrapS=wrapT=ClampToEdgeWrapping、magFilter=LinearFilter、
/// minFilter=LinearMipmapLinearFilter、repeat=(1,1)、offset=(0,0)、
/// center=(0,0)、rotation=0、channel=0、flipY=true、
/// colorSpace=NoColorSpace)
pub fn Texture::new() -> Texture {
  texture_id_counter.val = texture_id_counter.val + 1UL
  {
    id: texture_id_counter.val,
    wrap_s: ClampToEdge,
    wrap_t: ClampToEdge,
    mag_filter: Linear,
    min_filter: LinearMipmapLinear,
    repeat: @math3d.Vector2::new(1.0, 1.0),
    offset: @math3d.Vector2::zero(),
    center: @math3d.Vector2::zero(),
    rotation: 0.0,
    channel: 0,
    flip_y: true,
    color_space: No,
    anisotropy: 1,
    source: None,
  }
}

///| 从 RGBA8 像素构造带 mip 链的纹理(紧排行,长度须为 w*h*4;
///| 源 version=0,对齐 r186 new Source(data))
pub fn Texture::from_rgba(width : Int, height : Int, pixels : Bytes) -> Texture {
  let t = Texture::new()
  t.source = Some(TextureSource::from_rgba(width, height, pixels))
  t
}

///| 重设像素并重建 mip 链(运行时动态改纹理用,如履带滚动偏移走
///| UV offset 无需重建;整图替换才用这个)。源 version 自动 +1,
/// GPU 缓存层据此重上传全 mip 链(替代手动 invalidate_texture,
///| 后者仍可用且语义等价);无源时新建源(version=0)
pub fn Texture::set_rgba(
  self : Texture,
  width : Int,
  height : Int,
  pixels : Bytes,
) -> Unit {
  match self.source {
    Some(src) => src.set_data(width, height, pixels)
    None =>
      self.source = Some(TextureSource::from_rgba(width, height, pixels))
  }
}

///| 置位纹理更新标记:委托像素源 version 自增(r186
///| Texture.needsUpdate=true 同时自增 texture.version 与
///| source.version,本仓 Texture 无独立 version 载体,坍缩为
///| source 单层;采样参数变更不在此面,仍走 invalidate_texture)。
///| 无源时无操作(r186 恒有 Source,本仓 None 为占位纹理)
pub fn Texture::needs_update(self : Texture) -> Unit {
  match self.source {
    Some(src) => src.needs_update()
    None => ()
  }
}

///| UV 变换矩阵:repeat/offset/rotation/center 复合成
///| T(offset)·T(center)·R(rotation)·T(-center)·S(repeat)
///| (r186 Texture.updateMatrix 同式,经 Matrix3::set_uv_transform
///| 逐元素展开)。【偏差记档】r186 缓存于 this.matrix 字段,本仓
///| 每次现算返回新矩阵(无缓存字段,消费方(阶段 2 WGSL uv_tr)
///| 按帧取用)
pub fn Texture::uv_transform_matrix(self : Texture) -> @math3d.Matrix3 {
  @math3d.Matrix3::set_uv_transform(
    self.offset.x,
    self.offset.y,
    self.repeat.x,
    self.repeat.y,
    self.rotation,
    self.center.x,
    self.center.y,
  )
}

///| RGBA8 紧排图像行序垂直翻转(解码层 flipY 消费辅助):
///| 第 y 行 ↔ 第 h-1-y 行互换,逐字节拷贝返回新 Bytes。
///| 上传/解码接线留阶段 2(见文件头记档)
pub fn flipped_from_rgba(
  width : Int,
  height : Int,
  pixels : Bytes,
) -> Bytes {
  let row = width * 4
  let out : FixedArray[Byte] = FixedArray::make(height * row, b'\x00')
  for y in 0..<height {
    let src_off = y * row
    let dst_off = (height - 1 - y) * row
    for i in 0..<row {
      out[dst_off + i] = pixels[src_off + i]
    }
  }
  Bytes::from_array(out[:])
}

///| CPU 盒式滤波生成 mip 链:每层 2×2 平均到下一层,直到 1×1;
///| 非二次幂尺寸按 floor(w/2)/floor(h/2) 收缩(与 WebGL1 不同,
///| WebGPU/wgpu 允许非二次幂 mip,尺寸取 ceil(w/2) 收缩)。
pub fn generate_mip_chain(
  width : Int,
  height : Int,
  pixels : Bytes,
) -> Array[Bytes] {
  let mips : Array[Bytes] = [pixels]
  let mut w = width
  let mut h = height
  let mut cur = pixels
  while w > 1 || h > 1 {
    let nw = if w > 1 { (w + 1) / 2 } else { 1 }
    let nh = if h > 1 { (h + 1) / 2 } else { 1 }
    let next : FixedArray[Byte] = FixedArray::make(nw * nh * 4, b'\x00')
    for y in 0..<nh {
      for x in 0..<nw {
        // 源 2×2 块(越界 clamp 到边缘)
        let x0 = x * 2
        let y0 = y * 2
        let x1 = if x0 + 1 < w { x0 + 1 } else { x0 }
        let y1 = if y0 + 1 < h { y0 + 1 } else { y0 }
        for c in 0..<4 {
          let s00 = cur[(y0 * w + x0) * 4 + c].to_int() & 0xFF
          let s01 = cur[(y0 * w + x1) * 4 + c].to_int() & 0xFF
          let s10 = cur[(y1 * w + x0) * 4 + c].to_int() & 0xFF
          let s11 = cur[(y1 * w + x1) * 4 + c].to_int() & 0xFF
          next[(y * nw + x) * 4 + c] =
            ((s00 + s01 + s10 + s11 + 2) / 4).to_byte()
        }
      }
    }
    let nb = Bytes::from_array(next[:])
    mips.push(nb)
    cur = nb
    w = nw
    h = nh
  }
  mips
}
