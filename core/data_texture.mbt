// three.js DataTexture 迁移(数据层,← r186 src/textures/DataTexture.js):
// 原始数值数组直接构纹理,不走图像解码。GPU 上传路径属阶段 2
// (textures 中期/Bindings 批,to_wgpu_format 映射先行),本批只落
// 数据面与默认值语义。
// 【format 最小集记档】r186 为 format(1023 RGBA/1028 Red/1030 RG…)×
// type(1009 UnsignedByte/1015 Float…)二维常数组合,本仓收敛为四个
// 组合枚举变体(RGBA8/R8/RG8 字节族 + R32F 浮点族)——覆盖数据纹理
// 常用面(高度图 R8/R32F、掩码 R8、查找表 RGBA8/RG8);RGBFormat(1022)
// 上游已弃、sRGB 族/Integer 族/SNORM 族无消费面,均不设(宁缺勿假,
// 阶段 2 需要时按 wgpu_mbt 常量表扩)。
// 【数据口径记档】data 取 Array[Double] 为 F32 模拟承载(同
// BufferAttribute 约定):unorm 族按 0..255 字节值存 Double,
// R32Float 存原值;长度约定 w*h×texel_components。

///| DataTexture 像素格式(r186 format×type 组合的最小可用集)
pub(all) enum TextureDataFormat {
  /// RGBA 四分量无符号字节(r186 RGBAFormat=1023+UnsignedByteType=1009)
  Rgba8Unorm
  /// 双分量无符号字节(r186 RGFormat=1030+UnsignedByteType=1009)
  Rg8Unorm
  /// 单分量无符号字节(r186 RedFormat=1028+UnsignedByteType=1009)
  R8Unorm
  /// 单分量 32 位浮点(r186 RedFormat=1028+FloatType=1015)
  R32Float
} derive(Debug)

pub extend TextureDataFormat with Debug::{to_repr}

///| 每 texel 分量数(数据长度一致性:长度 = w*h×分量数)
pub fn TextureDataFormat::texel_components(
  self : TextureDataFormat,
) -> Int {
  match self {
    Rgba8Unorm => 4
    Rg8Unorm => 2
    R8Unorm | R32Float => 1
  }
}

///| 映射到 wgpu_mbt 0.16.2 的 TextureFormat 名(纯数据层出口,
///| 返回 wgpu 纹理格式名串;GPU 侧消费属阶段 2)。对应常数已按
///| .mooncakes wgpu_mbt 0.16.2 pkg.generated.mbti 核实:
///| rgba8unorm ↔ TEXTURE_FORMAT_RGBA8_UNORM=0x16、
///| r8unorm ↔ TEXTURE_FORMAT_R8_UNORM=0x01、
///| rg8unorm ↔ TEXTURE_FORMAT_RG8_UNORM=0x0A、
///| r32float ↔ TEXTURE_FORMAT_R32_FLOAT=0x0E
pub fn TextureDataFormat::to_wgpu_format(
  self : TextureDataFormat,
) -> String {
  match self {
    Rgba8Unorm => "rgba8unorm"
    Rg8Unorm => "rg8unorm"
    R8Unorm => "r8unorm"
    R32Float => "r32float"
  }
}

///| 原始数据纹理(r186 DataTexture 数据层;MoonBit 无继承,采样参数
///| 与 Texture 同族字段扁平承载,默认值对齐 r186 构造器覆写:
/// magFilter=minFilter=NearestFilter、generateMipmaps=false、
/// flipY=false、wrapS=wrapT=ClampToEdge、colorSpace=NoColorSpace)
pub(all) struct DataTexture {
  /// 像素数据(紧排,w*h×texel_components;unorm 族 0..255、R32Float 原值)
  data : Array[Double]
  width : Int
  height : Int
  format : TextureDataFormat
  /// U 方向环绕(r186 默认 ClampToEdge)
  mut wrap_s : Wrapping
  /// V 方向环绕(r186 默认 ClampToEdge)
  mut wrap_t : Wrapping
  /// 放大采样(r186 覆写默认 Nearest)
  mut mag_filter : TextureFilter
  /// 缩小采样(r186 覆写默认 Nearest)
  mut min_filter : TextureFilter
  /// 色彩空间标注(r186 默认 NoColorSpace)
  mut color_space : ColorSpace
  /// 是否生成 mip 链(r186 覆写默认 false;数据纹理逐 texel 精确取值)
  mut generate_mipmaps : Bool
  /// 上传时垂直翻转(r186 覆写默认 false,区别于 Texture 的 true)
  mut flip_y : Bool
}

///| 构造(r186 DataTexture(data, width=1, height=1, format=RGBAFormat)
///| 同默认;采样参数取 r186 覆写默认 Nearest/Nearest)
pub fn DataTexture::new(
  data : Array[Double],
  width? : Int,
  height? : Int,
  format? : TextureDataFormat,
) -> DataTexture {
  {
    data,
    width: width.unwrap_or(1),
    height: height.unwrap_or(1),
    format: format.unwrap_or(Rgba8Unorm),
    wrap_s: ClampToEdge,
    wrap_t: ClampToEdge,
    mag_filter: Nearest,
    min_filter: Nearest,
    color_space: No,
    generate_mipmaps: false,
    flip_y: false,
  }
}

///| 数据长度一致性:w*h×texel_components(r186 无此校验面,
///| 本仓为阶段 2 上传路径提供的纯断言辅助)
pub fn DataTexture::expected_data_length(self : DataTexture) -> Int {
  self.width * self.height * self.format.texel_components()
}
