// three.js ColorManagement 迁移:纯函数式色彩空间转换工具(规划 §2.1)。
// r186 以模块级可变单例承载 ColorManagement.enabled/workingColorSpace
// 两项运行期开关;moonbit 无全局可变状态惯例,且本仓工作色彩空间固定
// 为 LinearSRGB(WebGPU 线性工作色彩空间语义),故不复刻开关,落成
// 显式参数的纯函数:同名 srgb_to_linear/linear_to_srgb 对拍公式
// (0.04045/0.0031308 分段线性-幂插值,r186 导出的 SRGBToLinear/
// LinearToSRGB 同式)、srgb_transfer_func 方向分派、convert_color_space
// 显式 source/target 转换。r186 的 toXYZ/fromXYZ 基矩阵仅在两空间
// 基色(primaries)不同时参与,本批仅有的 sRGB 与 LinearSRGB 共享
// REC709 基色,矩阵环节为恒等,不迁 Matrix3 矩阵路径(待基色不同的
// 色彩空间报到时再补)。
// 接线留待阶段 2:纹理上传(sRGB 解码进工作空间)与输出编码
// (线性→sRGB)两处,renderers 层调用本工具。
// 另:core 包 textures 侧已有一枚同名 ColorSpace 枚举(core/texture.mbt,
// No/SRGB/LinearSRGB 构造子);阶段 2 接线时统一口径(或以本枚举为源,
// core 侧做映射),本批不动 core。

///| 色彩空间标识(r186 constants.js 字符串常数的枚举化)
pub(all) enum ColorSpace {
  /// sRGB(SRGBColorSpace="srgb",sRGB 传递函数)
  SRGBColorSpace
  /// 线性 sRGB(LinearSRGBColorSpace="srgb-linear",线性传递;
  /// 本仓工作色彩空间)
  LinearSRGBColorSpace
  /// 无色彩空间(NoColorSpace="",不参与转换)
  NoColorSpace
} derive(Debug)

pub extend ColorSpace with Debug::{to_repr}

///| r186 字符串常数:SRGBColorSpace="srgb"、
///| LinearSRGBColorSpace="srgb-linear"、NoColorSpace=""
pub fn ColorSpace::to_string(self : ColorSpace) -> String {
  match self {
    SRGBColorSpace => "srgb"
    LinearSRGBColorSpace => "srgb-linear"
    NoColorSpace => ""
  }
}

// 色彩空间标识相等(r186 以字符串相等判同空间;枚举 == 不直接用,
// 模式匹配显式列全)
fn cm_space_eq(a : ColorSpace, b : ColorSpace) -> Bool {
  match (a, b) {
    (SRGBColorSpace, SRGBColorSpace) => true
    (LinearSRGBColorSpace, LinearSRGBColorSpace) => true
    (NoColorSpace, NoColorSpace) => true
    _ => false
  }
}

///| 色彩空间转换工具命名空间(只承载静态方法,不实例化;MathUtils 同式)
pub(all) struct ColorManagement {}

///| sRGB→线性(EOTF;<0.04045 走线性段斜率 0.0773993808=1/12.92,
///| 否则幂段 (0.9478672986c+0.0521327014)^2.4;
///| three.js ColorManagement.SRGBToLinear 同式)
pub fn ColorManagement::srgb_to_linear(c : Double) -> Double {
  if c < 0.04045 {
    c * 0.0773993808
  } else {
    @math.pow(c * 0.9478672986 + 0.0521327014, 2.4)
  }
}

///| 线性→sRGB(OETF;<0.0031308 走线性段斜率 12.92,
///| 否则幂段 1.055*c^0.41666-0.055;
///| three.js ColorManagement.LinearToSRGB 同式)
pub fn ColorManagement::linear_to_srgb(c : Double) -> Double {
  if c < 0.0031308 {
    c * 12.92
  } else {
    1.055 * @math.pow(c, 0.41666) - 0.055
  }
}

///| sRGB 传递函数按方向应用(to_linear=true 为 sRGB→线性解码,
///| false 为线性→sRGB 编码;r186 spaces[*].transfer 分派的纯函数化,
///| Linear 传递为恒等)
pub fn ColorManagement::srgb_transfer_func(
  c : Double,
  to_linear : Bool,
) -> Double {
  if to_linear {
    ColorManagement::srgb_to_linear(c)
  } else {
    ColorManagement::linear_to_srgb(c)
  }
}

///| 色彩空间转换(source/target 显式给定;r186 ColorManagement.convert
///| 同式 —— 相同空间或任一为 NoColorSpace 时原样返回,其 enabled=false
///| 分支在纯函数式下统一并入该短路;源空间 sRGB 先逐通道解码,
///| 目标空间 sRGB 再逐通道编码)
pub fn ColorManagement::convert_color_space(
  color : Color,
  source : ColorSpace,
  target : ColorSpace,
) -> Color {
  if cm_space_eq(source, target) ||
    source is NoColorSpace ||
    target is NoColorSpace {
    return color
  }
  let mut c = color
  if source is SRGBColorSpace {
    c = {
      r: ColorManagement::srgb_to_linear(c.r),
      g: ColorManagement::srgb_to_linear(c.g),
      b: ColorManagement::srgb_to_linear(c.b),
    }
  }
  if target is SRGBColorSpace {
    c = {
      r: ColorManagement::linear_to_srgb(c.r),
      g: ColorManagement::linear_to_srgb(c.g),
      b: ColorManagement::linear_to_srgb(c.b),
    }
  }
  c
}

///| 指定空间 → 工作色彩空间(r186 colorSpaceToWorking;
///| 工作空间固定 LinearSRGB)
pub fn ColorManagement::color_space_to_working(
  color : Color,
  source : ColorSpace,
) -> Color {
  ColorManagement::convert_color_space(color, source, LinearSRGBColorSpace)
}

///| 工作色彩空间 → 指定空间(r186 workingToColorSpace)
pub fn ColorManagement::working_to_color_space(
  color : Color,
  target : ColorSpace,
) -> Color {
  ColorManagement::convert_color_space(color, LinearSRGBColorSpace, target)
}
