///|
test "ColorManagement srgb_to_linear(0/1/0.04045 边界)" {
  debug_inspect(@math3d.ColorManagement::srgb_to_linear(0.0) == 0.0, content="true")
  debug_inspect(
    (@math3d.ColorManagement::srgb_to_linear(1.0) - 1.0).abs() < 1.0e-12,
    content="true",
  )
  // 阈值点 0.04045 本身走幂分支(判定为严格 <,与 three.js 同式)
  debug_inspect(
    (@math3d.ColorManagement::srgb_to_linear(0.04045) - 0.0031308072813303342).abs() < 1.0e-15,
    content="true",
  )
  // 线性分支(纯乘法,精确):0.0404*0.0773993808
  debug_inspect(
    @math3d.ColorManagement::srgb_to_linear(0.0404) == 0.0031269349843199997,
    content="true",
  )
  debug_inspect(
    (@math3d.ColorManagement::srgb_to_linear(0.5) - 0.2140411404715882).abs() < 1.0e-15,
    content="true",
  )
  debug_inspect(
    (@math3d.ColorManagement::srgb_to_linear(0.25) - 0.050876088164650994).abs() < 1.0e-15,
    content="true",
  )
}

///|
test "ColorManagement linear_to_srgb(0/1/0.0031308 边界)" {
  debug_inspect(@math3d.ColorManagement::linear_to_srgb(0.0) == 0.0, content="true")
  // 1.055*1-0.055 的浮点舍入:1 与结果差 < 1e-12(实际 0.9999999999999999)
  debug_inspect(
    (@math3d.ColorManagement::linear_to_srgb(1.0) - 1.0).abs() < 1.0e-12,
    content="true",
  )
  // 线性分支(纯乘法,精确):0.003*12.92=0.03876
  debug_inspect(
    @math3d.ColorManagement::linear_to_srgb(0.003) == 0.03876,
    content="true",
  )
  // 阈值点 0.0031308 本身走幂分支(严格 <)
  debug_inspect(
    (@math3d.ColorManagement::linear_to_srgb(0.0031308) - 0.040453576944652785).abs() < 1.0e-15,
    content="true",
  )
  debug_inspect(
    (@math3d.ColorManagement::linear_to_srgb(0.5) - 0.7353606352856508).abs() < 1.0e-15,
    content="true",
  )
}

///|
test "ColorManagement srgb_transfer_func 双向与 sRGB↔Linear 往返" {
  debug_inspect(
    @math3d.ColorManagement::srgb_transfer_func(0.5, true) ==
      @math3d.ColorManagement::srgb_to_linear(0.5),
    content="true",
  )
  debug_inspect(
    @math3d.ColorManagement::srgb_transfer_func(0.5, false) ==
      @math3d.ColorManagement::linear_to_srgb(0.5),
    content="true",
  )
  // 往返误差 ~6e-6:three.js 传递常数只取 10 位有效数字,与 three.js
  // 行为一致的固有舍入,非本实现偏差
  debug_inspect(
    (@math3d.ColorManagement::linear_to_srgb(
        @math3d.ColorManagement::srgb_to_linear(0.5),
      ) -
      0.5).abs() < 1.0e-5,
    content="true",
  )
  debug_inspect(
    (@math3d.ColorManagement::linear_to_srgb(
        @math3d.ColorManagement::srgb_to_linear(0.25),
      ) -
      0.25).abs() < 1.0e-5,
    content="true",
  )
  debug_inspect(
    (@math3d.ColorManagement::linear_to_srgb(
        @math3d.ColorManagement::srgb_to_linear(0.9),
      ) -
      0.9).abs() < 1.0e-5,
    content="true",
  )
  debug_inspect(
    (@math3d.ColorManagement::srgb_to_linear(
        @math3d.ColorManagement::linear_to_srgb(0.2),
      ) -
      0.2).abs() < 1.0e-5,
    content="true",
  )
}

///|
test "ColorManagement convert_color_space(显式参数式)" {
  let c = @math3d.Color::new(0.5, 0.25, 0.0404)
  // sRGB → LinearSRGB:逐通道解码
  let lin = @math3d.ColorManagement::convert_color_space(
    c,
    @math3d.ColorSpace::SRGBColorSpace,
    @math3d.ColorSpace::LinearSRGBColorSpace,
  )
  debug_inspect(lin.r == @math3d.ColorManagement::srgb_to_linear(0.5), content="true")
  debug_inspect(lin.g == @math3d.ColorManagement::srgb_to_linear(0.25), content="true")
  debug_inspect(lin.b == @math3d.ColorManagement::srgb_to_linear(0.0404), content="true")
  // LinearSRGB → sRGB:逐通道编码(与上互逆,往返容差同上)
  let back = @math3d.ColorManagement::convert_color_space(
    lin,
    @math3d.ColorSpace::LinearSRGBColorSpace,
    @math3d.ColorSpace::SRGBColorSpace,
  )
  debug_inspect(
    (back.r - 0.5).abs() < 1.0e-5 &&
    (back.g - 0.25).abs() < 1.0e-5 &&
    (back.b - 0.0404).abs() < 1.0e-7,
    content="true",
  )
  // 同空间 / NoColorSpace:原样返回(r186 convert 的 falsy 短路口径)
  debug_inspect(
    @math3d.ColorManagement::convert_color_space(
      c,
      @math3d.ColorSpace::SRGBColorSpace,
      @math3d.ColorSpace::SRGBColorSpace,
    ).equals(c),
    content="true",
  )
  debug_inspect(
    @math3d.ColorManagement::convert_color_space(
      c,
      @math3d.ColorSpace::NoColorSpace,
      @math3d.ColorSpace::LinearSRGBColorSpace,
    ).equals(c),
    content="true",
  )
  debug_inspect(
    @math3d.ColorManagement::convert_color_space(
      c,
      @math3d.ColorSpace::SRGBColorSpace,
      @math3d.ColorSpace::NoColorSpace,
    ).equals(c),
    content="true",
  )
  // 工作色彩空间(固定 LinearSRGB)双向便捷面
  debug_inspect(
    @math3d.ColorManagement::color_space_to_working(
      c,
      @math3d.ColorSpace::SRGBColorSpace,
    ).equals(lin),
    content="true",
  )
  debug_inspect(
    @math3d.ColorManagement::working_to_color_space(
      lin,
      @math3d.ColorSpace::SRGBColorSpace,
    ).equals(back),
    content="true",
  )
}

///|
test "ColorSpace to_string(r186 字符串常数)" {
  debug_inspect(
    @math3d.ColorSpace::SRGBColorSpace.to_string() == "srgb",
    content="true",
  )
  debug_inspect(
    @math3d.ColorSpace::LinearSRGBColorSpace.to_string() == "srgb-linear",
    content="true",
  )
  debug_inspect(
    @math3d.ColorSpace::NoColorSpace.to_string() == "",
    content="true",
  )
}
