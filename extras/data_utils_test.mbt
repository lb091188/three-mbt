// extras 包 DataUtils 半精度转换测试:基准 = threejs-ref build/three.cjs
// (r187dev)THREE.DataUtils.toHalfFloat/fromHalfFloat 同输入实跑输出的
// 16 位位模式/单精度值逐项对拍(位级),非自洽。覆盖 0/±1/±0.5/±65504/
// 次正规数(最大/最小)/下溢归零/超界饱和/往返,以及 ±Inf/NaN 位型路径。

///| +∞(位型等价 @double.infinity)
fn pos_inf() -> Double {
  0x7FF0000000000000L.reinterpret_as_double()
}

///| −∞(位型等价 @double.neg_infinity)
fn neg_inf() -> Double {
  0xFFF0000000000000L.reinterpret_as_double()
}

///| NaN(0.0/0.0 的 IEEE 结果)
fn nan_d() -> Double {
  0.0 / 0.0
}

test "DataUtils:to_half_float 位模式与 three.cjs 实跑逐项一致" {
  // 0/±1/±0.5(r186 实跑:0, 15360=0x3C00, 48128=0xBC00, 14336, 47104)
  debug_inspect(@extras.to_half_float(0.0), content="0")
  debug_inspect(@extras.to_half_float(1.0), content="15360")
  debug_inspect(@extras.to_half_float(-1.0), content="48128")
  debug_inspect(@extras.to_half_float(0.5), content="14336")
  debug_inspect(@extras.to_half_float(-0.5), content="47104")
  // ±65504(半精度最大有限值;0x7BFF/0xFBFF)
  debug_inspect(@extras.to_half_float(65504.0), content="31743")
  debug_inspect(@extras.to_half_float(-65504.0), content="64511")
  // 超界饱和:70000/±1e30 均钳到 ±65504 位型(r186 clamp 同式)
  debug_inspect(@extras.to_half_float(70000.0), content="31743")
  debug_inspect(@extras.to_half_float(-70000.0), content="64511")
  debug_inspect(@extras.to_half_float(1.0e30), content="31743")
  debug_inspect(@extras.to_half_float(-1.0e30), content="64511")
  // 次正规数:2^-24(最小次正规,位型 1)与 6.1e-5(最大次正规,位型 1023)
  debug_inspect(@extras.to_half_float(5.9604644775390625e-8), content="1")
  debug_inspect(@extras.to_half_float(6.1e-5), content="1023")
  // 下溢归零:1e-8 与 2.98e-8 均不足半个最小次正规 → 0
  debug_inspect(@extras.to_half_float(1.0e-8), content="0")
  debug_inspect(@extras.to_half_float(2.9802322e-8), content="0")
  // 常规数舍入:0.1 → 11878,π → 16968(r186 实跑)
  debug_inspect(@extras.to_half_float(0.1), content="11878")
  debug_inspect(@extras.to_half_float(3.141592653589793), content="16968")
  // ±Inf 输入:|Inf|>65504 走 clamp 饱和分支(与 70000 同路)
  debug_inspect(@extras.to_half_float(pos_inf()), content="31743")
  debug_inspect(@extras.to_half_float(neg_inf()), content="64511")
  // NaN 输入:clamp 保 NaN,f32 指数域 0xFF → 0x7C00 + 尾数高位 = 0x7E00
  debug_inspect(@extras.to_half_float(nan_d()), content="65024")
}

test "DataUtils:from_half_float 位模式与 three.cjs 实跑逐项一致" {
  debug_inspect(tclose(@extras.from_half_float(0), 0.0), content="true")
  // 最小次正规 2^-24
  debug_inspect(
    tclose(@extras.from_half_float(1), 5.9604644775390625e-8),
    content="true",
  )
  debug_inspect(tclose(@extras.from_half_float(15360), 1.0), content="true")
  debug_inspect(tclose(@extras.from_half_float(48128), -1.0), content="true")
  debug_inspect(tclose(@extras.from_half_float(14336), 0.5), content="true")
  debug_inspect(tclose(@extras.from_half_float(47104), -0.5), content="true")
  debug_inspect(tclose(@extras.from_half_float(31743), 65504.0), content="true")
  debug_inspect(tclose(@extras.from_half_float(64511), -65504.0), content="true")
  // 次正规区中间值(r186 实跑)
  debug_inspect(
    tclose(@extras.from_half_float(853), 5.0842761993408203e-5),
    content="true",
  )
  debug_inspect(tclose(@extras.from_half_float(1024), 6.103515625e-5), content="true")
  debug_inspect(tclose(@extras.from_half_float(15872), 1.5), content="true")
  // ±Inf 位型(0x7C00/0xFC00)
  debug_inspect(@extras.from_half_float(31744) == pos_inf(), content="true")
  debug_inspect(@extras.from_half_float(64512) == neg_inf(), content="true")
  // NaN 位型(0x7E00)
  debug_inspect(@extras.from_half_float(65024).is_nan(), content="true")
}

test "DataUtils:半精度往返(to→from)与 three.cjs 实跑一致" {
  // 精确可表示值往返恒等
  debug_inspect(tclose(@extras.from_half_float(@extras.to_half_float(1.0)), 1.0), content="true")
  debug_inspect(
    tclose(@extras.from_half_float(@extras.to_half_float(-1.0)), -1.0),
    content="true",
  )
  debug_inspect(
    tclose(@extras.from_half_float(@extras.to_half_float(0.5)), 0.5),
    content="true",
  )
  debug_inspect(
    tclose(@extras.from_half_float(@extras.to_half_float(65504.0)), 65504.0),
    content="true",
  )
  debug_inspect(
    tclose(@extras.from_half_float(@extras.to_half_float(-65504.0)), -65504.0),
    content="true",
  )
  // 超界值往返落到饱和端点 ±65504
  debug_inspect(
    tclose(@extras.from_half_float(@extras.to_half_float(70000.0)), 65504.0),
    content="true",
  )
  debug_inspect(
    tclose(@extras.from_half_float(@extras.to_half_float(-70000.0)), -65504.0),
    content="true",
  )
  // 次正规往返:6.1e-5 → 1023 → 6.0975551605224609e-5(r186 实跑)
  debug_inspect(
    tclose(
      @extras.from_half_float(@extras.to_half_float(6.1e-5)),
      6.0975551605224609e-5,
    ),
    content="true",
  )
  // 常规数往返带半精度舍入(r186 实跑值)
  debug_inspect(
    tclose(@extras.from_half_float(@extras.to_half_float(0.1)), 0.0999755859375),
    content="true",
  )
  debug_inspect(
    tclose(
      @extras.from_half_float(@extras.to_half_float(3.141592653589793)),
      3.140625,
    ),
    content="true",
  )
  // 下溢归零往返:1e-8 → 0 → 0
  debug_inspect(
    tclose(@extras.from_half_float(@extras.to_half_float(1.0e-8)), 0.0),
    content="true",
  )
}
