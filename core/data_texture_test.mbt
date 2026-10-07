// core 包黑盒测试:DataTexture 数据层(对齐 three.js r186 DataTexture
// 构造器覆写默认值,three.cjs 0.186.0 实跑对拍)。

///|
test "DataTexture 构造默认值对齐 r186(three.cjs 实跑)" {
  // three.cjs:new THREE.DataTexture() →
  //   magFilter=minFilter=NearestFilter(1003)、generateMipmaps=false、
  //   flipY=false、image={data:null,width:1,height:1}、
  //   format=RGBAFormat(1023)+UnsignedByteType(1009)、
  //   wrapS=wrapT=ClampToEdge、colorSpace=NoColorSpace
  let dt = @core.DataTexture::new([])
  debug_inspect(dt.width, content="1")
  debug_inspect(dt.height, content="1")
  debug_inspect(dt.mag_filter.to_int(), content="1003")
  debug_inspect(dt.min_filter.to_int(), content="1003")
  debug_inspect(dt.generate_mipmaps, content="false")
  // r186 DataTexture 覆写 flipY=false(区别于 Texture 默认 true)
  debug_inspect(dt.flip_y, content="false")
  debug_inspect(dt.wrap_s is @core.Wrapping::ClampToEdge, content="true")
  debug_inspect(dt.wrap_t is @core.Wrapping::ClampToEdge, content="true")
  debug_inspect(dt.color_space.to_string() == "", content="true")
  debug_inspect(dt.format is @core.TextureDataFormat::Rgba8Unorm, content="true")
  // 字段可写(采样参数与纹理同族)
  dt.mag_filter = @core.TextureFilter::Linear
  dt.min_filter = @core.TextureFilter::LinearMipmapLinear
  dt.generate_mipmaps = true
  dt.flip_y = true
  debug_inspect(dt.mag_filter.to_int(), content="1006")
  debug_inspect(dt.min_filter.to_int(), content="1008")
  debug_inspect(dt.generate_mipmaps, content="true")
  debug_inspect(dt.flip_y, content="true")
}

///|
test "TextureDataFormat::to_wgpu_format 映射表逐项(wgpu_mbt 0.16.2 常数对照)" {
  // 只锁已实现格式;对应 wgpu_mbt 常数(pkg.generated.mbti 核实):
  // rgba8unorm=TEXTURE_FORMAT_RGBA8_UNORM(0x16)、
  // rg8unorm=TEXTURE_FORMAT_RG8_UNORM(0x0A)、
  // r8unorm=TEXTURE_FORMAT_R8_UNORM(0x01)、
  // r32float=TEXTURE_FORMAT_R32_FLOAT(0x0E)
  debug_inspect(
    @core.TextureDataFormat::Rgba8Unorm.to_wgpu_format(),
    content="\"rgba8unorm\"",
  )
  debug_inspect(
    @core.TextureDataFormat::Rg8Unorm.to_wgpu_format(),
    content="\"rg8unorm\"",
  )
  debug_inspect(
    @core.TextureDataFormat::R8Unorm.to_wgpu_format(),
    content="\"r8unorm\"",
  )
  debug_inspect(
    @core.TextureDataFormat::R32Float.to_wgpu_format(),
    content="\"r32float\"",
  )
}

///|
test "texel_components 分量数(RGBA8=4/RG8=2/R8=R32F=1)" {
  debug_inspect(
    @core.TextureDataFormat::Rgba8Unorm.texel_components(),
    content="4",
  )
  debug_inspect(
    @core.TextureDataFormat::Rg8Unorm.texel_components(),
    content="2",
  )
  debug_inspect(
    @core.TextureDataFormat::R8Unorm.texel_components(),
    content="1",
  )
  debug_inspect(
    @core.TextureDataFormat::R32Float.texel_components(),
    content="1",
  )
}

///|
test "DataTexture w/h/数据长度一致性(约定断言)" {
  // 4×3 RGBA8:长度 = 4*3*4 = 48
  let rgba = @core.DataTexture::new(
    Array::makei(48, i => (i % 256).to_double()),
    width=4,
    height=3,
  )
  debug_inspect(rgba.expected_data_length(), content="48")
  debug_inspect((rgba.data.length() == rgba.expected_data_length()), content="true")
  // 5×2 R32Float 高度图:长度 = 5*2*1 = 10(单分量浮点)
  let hmap = @core.DataTexture::new(
    Array::makei(10, i => i.to_double() * 0.5),
    width=5,
    height=2,
    format=@core.TextureDataFormat::R32Float,
  )
  debug_inspect(hmap.format is @core.TextureDataFormat::R32Float, content="true")
  debug_inspect(hmap.expected_data_length(), content="10")
  debug_inspect((hmap.data.length() == hmap.expected_data_length()), content="true")
  // 数据逐项存取原值(unorm 族 0..255 字节值、浮点族原值,同 Buffer
  // 口径)
  debug_inspect(rgba.data[47], content="47")
  debug_inspect(hmap.data[9], content="4.5")
}
