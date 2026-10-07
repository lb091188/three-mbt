// core 包黑盒测试:Texture 数据层(对齐 three.js Texture 默认值与常数表)。

///|
test "Texture 默认值对齐 three.js 构造器" {
  let t = @core.Texture::new()
  debug_inspect(t.wrap_s.to_int(), content="1001")
  debug_inspect(t.wrap_t.to_int(), content="1001")
  debug_inspect(t.mag_filter.to_int(), content="1006")
  debug_inspect(t.min_filter.to_int(), content="1008")
  debug_inspect(t.repeat.x, content="1")
  debug_inspect(t.repeat.y, content="1")
  debug_inspect(t.offset.x, content="0")
  debug_inspect(t.offset.y, content="0")
  debug_inspect(t.color_space.to_string() == "", content="true")
}

///|
test "Wrapping 常数表:Repeat=1000、ClampToEdge=1001、MirroredRepeat=1002" {
  debug_inspect(@core.Wrapping::Repeat.to_int(), content="1000")
  debug_inspect(@core.Wrapping::ClampToEdge.to_int(), content="1001")
  debug_inspect(@core.Wrapping::MirroredRepeat.to_int(), content="1002")
}

///|
test "TextureFilter 常数表:Nearest=1003 … LinearMipmapLinear=1008" {
  debug_inspect(@core.TextureFilter::Nearest.to_int(), content="1003")
  debug_inspect(
    @core.TextureFilter::NearestMipmapNearest.to_int(),
    content="1004",
  )
  debug_inspect(
    @core.TextureFilter::NearestMipmapLinear.to_int(),
    content="1005",
  )
  debug_inspect(@core.TextureFilter::Linear.to_int(), content="1006")
  debug_inspect(
    @core.TextureFilter::LinearMipmapNearest.to_int(),
    content="1007",
  )
  debug_inspect(
    @core.TextureFilter::LinearMipmapLinear.to_int(),
    content="1008",
  )
}

///|
test "ColorSpace 字符串常数对齐 three.js" {
  debug_inspect(@core.ColorSpace::No.to_string() == "", content="true")
  debug_inspect(
    @core.ColorSpace::SRGB.to_string() == "srgb",
    content="true",
  )
  debug_inspect(
    @core.ColorSpace::LinearSRGB.to_string() == "srgb-linear",
    content="true",
  )
}

///|
test "Texture 字段可写:采样参数与 UV 平铺/偏移" {
  let t = @core.Texture::new()
  t.wrap_s = @core.Wrapping::Repeat
  t.wrap_t = @core.Wrapping::MirroredRepeat
  t.mag_filter = @core.TextureFilter::Nearest
  t.min_filter = @core.TextureFilter::NearestMipmapLinear
  t.repeat = @math3d.Vector2::new(2.0, 3.0)
  t.offset = @math3d.Vector2::new(0.25, 0.5)
  t.color_space = @core.ColorSpace::SRGB
  debug_inspect(t.wrap_s.to_int(), content="1000")
  debug_inspect(t.wrap_t.to_int(), content="1002")
  debug_inspect(t.mag_filter.to_int(), content="1003")
  debug_inspect(t.min_filter.to_int(), content="1005")
  debug_inspect(t.repeat.x, content="2")
  debug_inspect(t.repeat.y, content="3")
  debug_inspect(t.offset.x, content="0.25")
  debug_inspect(t.offset.y, content="0.5")
  debug_inspect(t.color_space.to_string() == "srgb", content="true")
}

// —— textures 基座批:TextureSource version / channel·flipY / UV 变换出口
// (three.cjs 0.186.0 实跑对拍+手算,非自洽)——

///| f64 近似(三角函数项 native libm 与 V8 允许 1 ulp 级差异)
fn tex_close(a : Double, b : Double) -> Bool {
  (a - b).abs() < 1.0e-12
}

///|
test "Texture 新增数据面字段默认值对齐 r186 构造器(rotation/center/channel/flipY)" {
  // three.cjs:new THREE.Texture() →
  //   rotation=0、center=(0,0)、channel=0、flipY=true
  let t = @core.Texture::new()
  debug_inspect(t.rotation, content="0")
  debug_inspect(t.center.x, content="0")
  debug_inspect(t.center.y, content="0")
  debug_inspect(t.channel, content="0")
  debug_inspect(t.flip_y, content="true")
  // 可写
  t.rotation = 1.25
  t.center = @math3d.Vector2::new(0.5, 0.5)
  t.channel = 1
  t.flip_y = false
  debug_inspect(t.rotation, content="1.25")
  debug_inspect(t.center.x, content="0.5")
  debug_inspect(t.center.y, content="0.5")
  debug_inspect(t.channel, content="1")
  debug_inspect(t.flip_y, content="false")
}

///|
test "TextureSource version 语义:新建 0、set_rgba/needs_update 自增(three.cjs 实跑对拍)" {
  // three.cjs:new TextureSource().version === 0;
  // src.needsUpdate=true 两次 → version===2;
  // tex.needsUpdate=true → source.version 同步 +1
  let t = @core.Texture::from_rgba(2, 2, Bytes::makei(16, _ => b'\xff'))
  debug_inspect(t.source.unwrap().version, content="0")
  // set_rgba 数据替换:version +1(变更入口自动失效)
  t.set_rgba(2, 2, Bytes::makei(16, _ => b'\x80'))
  debug_inspect(t.source.unwrap().version, content="1")
  // 再次 set_rgba:再自增(两次 set 两次自增)
  t.set_rgba(1, 1, b"\x10\x20\x30\xff")
  debug_inspect(t.source.unwrap().version, content="2")
  // needs_update:置位自增(r186 set needsUpdate(true))
  t.needs_update()
  debug_inspect(t.source.unwrap().version, content="3")
  // 源级 needs_update 直调同面
  t.source.unwrap().needs_update()
  debug_inspect(t.source.unwrap().version, content="4")
  // 无源纹理 needs_update 无操作不崩(占位纹理)
  let e = @core.Texture::new()
  e.needs_update()
  debug_inspect(e.source is None, content="true")
  // 无源 set_rgba 走新建源分支(version 从 0 起,尺寸随新数据)
  e.set_rgba(2, 2, Bytes::makei(16, _ => b'\xff'))
  debug_inspect(e.source.unwrap().version, content="0")
  debug_inspect(e.source.unwrap().width, content="2")
}

///|
test "source 引用共享:r186 copy 共享 Source 后版本互见(实况锁)" {
  // three.cjs:Texture.copy 令 this.source = source.source(同一引用,
  // 不新建 Source),copy 收尾 needsUpdate=true 使共享源 version 再 +1
  // ——本仓 source 字段引用语义下 t2.source = t1.source 即同一对象,
  // t1 侧数据变更对 t2 可见
  let t1 = @core.Texture::from_rgba(2, 2, Bytes::makei(16, _ => b'\xff'))
  let t2 = @core.Texture::new()
  t2.source = t1.source
  debug_inspect(t2.source.unwrap().version, content="0")
  t1.set_rgba(2, 2, Bytes::makei(16, _ => b'\x80'))
  // 共享源:t2 观察到的 version 同步 +1、新数据可见
  debug_inspect(t2.source.unwrap().version, content="1")
  debug_inspect(t2.source.unwrap().mips[0][0] == b'\x80', content="true")
  // from_rgba 各建新源:版本独立互不干扰
  let a = @core.Texture::from_rgba(2, 2, Bytes::makei(16, _ => b'\xff'))
  let b_ = @core.Texture::from_rgba(2, 2, Bytes::makei(16, _ => b'\xff'))
  a.needs_update()
  debug_inspect(a.source.unwrap().version, content="1")
  debug_inspect(b_.source.unwrap().version, content="0")
}

///|
test "flipped_from_rgba:2×3 假图行序翻转逐字节(手算)" {
  // 2×3 RGBA,三行首字节分别 11/22/33(行内 4 字节 a b c d 各异)
  let px : Bytes = b"\x0b\x01\x02\x03" + b"\x0c\x04\x05\x06" +
    b"\x16\x07\x08\x09" + b"\x17\x0a\x0b\x0c" + b"\x21\x0d\x0e\x0f" +
    b"\x22\x10\x11\x12"
  let flipped = @core.flipped_from_rgba(2, 3, px)
  debug_inspect(flipped.length(), content="24")
  // 行 0 ↔ 行 2 互换,行 1 原位;逐字节比对
  let want : Bytes = b"\x21\x0d\x0e\x0f" + b"\x22\x10\x11\x12" +
    b"\x16\x07\x08\x09" + b"\x17\x0a\x0b\x0c" + b"\x0b\x01\x02\x03" +
    b"\x0c\x04\x05\x06"
  let mut all_eq = true
  for i in 0..<24 {
    if flipped[i] != want[i] {
      all_eq = false
    }
  }
  debug_inspect(all_eq, content="true")
  // 双重翻转还原
  let back = @core.flipped_from_rgba(2, 3, flipped)
  let mut roundtrip = true
  for i in 0..<24 {
    if back[i] != px[i] {
      roundtrip = false
    }
  }
  debug_inspect(roundtrip, content="true")
  // 单行翻转恒等
  let one = @core.flipped_from_rgba(3, 1, b"\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c")
  debug_inspect((one.length() == 12 && one[0] == b'\x01' && one[11] == b'\x0c'), content="true")
}

///|
test "Texture::uv_transform_matrix 与 three.cjs updateMatrix 同值(实跑对拍)" {
  // three.cjs:tex.offset.set(0.1,-0.2); tex.repeat.set(1.5,2);
  // tex.rotation = PI/3; tex.center.set(0.5,0.25); tex.updateMatrix();
  // → matrix.elements =
  // [0.7500000000000002,-1.7320508075688772,0,1.299038105676658,
  //  1.0000000000000002,0,-0.0997595264191645,0.6660254037844386,1]
  // (与 setUvTransform 同式,updateMatrix 只是搬运自身字段)
  let t = @core.Texture::new()
  t.offset = @math3d.Vector2::new(0.1, -0.2)
  t.repeat = @math3d.Vector2::new(1.5, 2.0)
  t.rotation = @math.PI / 3.0
  t.center = @math3d.Vector2::new(0.5, 0.25)
  let m = t.uv_transform_matrix()
  debug_inspect(
    tex_close(m.e[0], 0.7500000000000002) &&
    tex_close(m.e[1], -1.7320508075688772) &&
    m.e[2] == 0.0 &&
    tex_close(m.e[3], 1.299038105676658) &&
    tex_close(m.e[4], 1.0000000000000002) &&
    m.e[5] == 0.0 &&
    tex_close(m.e[6], -0.0997595264191645) &&
    tex_close(m.e[7], 0.6660254037844386) &&
    m.e[8] == 1.0,
    content="true",
  )
  // 默认参数(repeat=1,offset=0,rotation=0,center=0)→ 单位矩阵
  let u = @core.Texture::new().uv_transform_matrix()
  debug_inspect(
    u.e[0] == 1.0 && u.e[4] == 1.0 && u.e[8] == 1.0 && u.e[1] == 0.0 &&
    u.e[3] == 0.0 && u.e[6] == 0.0 && u.e[7] == 0.0,
    content="true",
  )
}
