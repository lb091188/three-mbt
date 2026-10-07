// three.js r186 src/extras/DataUtils.js(217 行)直译:Fast Half Float
// Conversions 查表法(http://www.fox-toolkit.org/ftp/fasthalffloatconversion.pdf),
// 表值与边界语义(65504 饱和钳位、±Inf/NaN 路径)逐字照源码。
//
// 位模式重解释:three.js 用 ArrayBuffer+Float32Array/Uint32View,本实现用
// Float::from_double(f64→f32 就近舍入,与 JS 向 Float32Array 写入同语义)+
// Float::reinterpret_as_uint / Float::reinterpret_from_uint 位级等价替换。
// 表用 UInt32 保存(mantissa/exponent 表含 ≥0x80000000 的位模式);两表
// 按位不重叠经 + 合并,和恒 < 2^32,无回绕。
//
// 偏差记档:①r186 对 |val| > 65504 走 console.warn(native 无控制台,裁剪),
// 钳位数值行为不变;②r186 模块加载时惰性建表一次,这里以包级 let 单例
// 等价;③shift 表以 Int 存(值域 1..24,MoonBit 移位量要求 Int)。

///| 半精度查表(r186 _generateTables;base/shift 按 f32 指数域低 9 位
///| [含符号] 索引,mantissa/exponent/offset 服务反向转换)
priv struct HalfTables {
  base_table : Array[UInt]
  shift_table : Array[Int]
  mantissa_table : Array[UInt]
  exponent_table : Array[UInt]
  offset_table : Array[Int]
}

///| 建表(r186 _generateTables 逐字)
fn build_half_tables() -> HalfTables {
  // float32 → float16 辅助表
  let base_table : Array[UInt] = Array::make(512, 0U)
  let shift_table : Array[Int] = Array::make(512, 0)
  for i in 0..<256 {
    let e = i - 127
    // i | 0x100 即加符号位槽位
    if e < -27 {
      // 极小数 (0, -0)
      base_table[i] = 0x0000U
      base_table[i | 0x100] = 0x8000U
      shift_table[i] = 24
      shift_table[i | 0x100] = 24
    } else if e < -14 {
      // 小数(去规格化)
      base_table[i] = 0x0400U >> (-e - 14)
      base_table[i | 0x100] = (0x0400U >> (-e - 14)) | 0x8000U
      shift_table[i] = -e - 1
      shift_table[i | 0x100] = -e - 1
    } else if e <= 15 {
      // 常规数
      base_table[i] = ((e + 15) << 10).reinterpret_as_uint()
      base_table[i | 0x100] = (((e + 15) << 10).reinterpret_as_uint()) |
        0x8000U
      shift_table[i] = 13
      shift_table[i | 0x100] = 13
    } else if e < 128 {
      // 大数(Infinity, -Infinity)
      base_table[i] = 0x7C00U
      base_table[i | 0x100] = 0xFC00U
      shift_table[i] = 24
      shift_table[i | 0x100] = 24
    } else {
      // 保持原样(NaN, Infinity, -Infinity)
      base_table[i] = 0x7C00U
      base_table[i | 0x100] = 0xFC00U
      shift_table[i] = 13
      shift_table[i | 0x100] = 13
    }
  }
  // float16 → float32 辅助表
  let mantissa_table : Array[UInt] = Array::make(2048, 0U)
  let exponent_table : Array[UInt] = Array::make(64, 0U)
  let offset_table : Array[Int] = Array::make(64, 0)
  for i in 1..<1024 {
    // 零填充尾数位
    let mut m = (i << 13).reinterpret_as_uint()
    let mut e = 0
    // 零指数
    // 规格化
    while (m & 0x00800000U) == 0U {
      m = m << 1
      // 指数递减(JS e -= 0x00800000,借 Int 有符号减法等价;最终
      // e ∈ [0x38000000, 0x38800000] 恒非负)
      e = e - 0x00800000
    }
    // 清除前导 1 位
    m = m & 0xFF7FFFFFU
    // 调整偏置
    e = e + 0x38800000
    mantissa_table[i] = m | e.reinterpret_as_uint()
  }
  for i in 1024..<2048 {
    mantissa_table[i] = 0x38000000U + ((i - 1024) << 13).reinterpret_as_uint()
  }
  for i in 1..<31 {
    exponent_table[i] = (i << 23).reinterpret_as_uint()
  }
  exponent_table[31] = 0x47800000U
  exponent_table[32] = 0x80000000U
  for i in 33..<63 {
    exponent_table[i] = 0x80000000U + ((i - 32) << 23).reinterpret_as_uint()
  }
  exponent_table[63] = 0xC7800000U
  for i in 1..<64 {
    if i != 32 {
      offset_table[i] = 1024
    }
  }
  { base_table, shift_table, mantissa_table, exponent_table, offset_table }
}

///| 半精度查表(进程内一次建表,等价 r186 模块级 _tables 惰性单例)
let half_tables : HalfTables = build_half_tables()

///| 单精度(f32)值 → 半精度位模式(r186 toHalfFloat):返回 16 位半精度
///| 的整数位型(0..65535);|val|>65504 钳到 ±65504(r186 同式,
///| 超界告警裁剪见文件头记档)
pub fn to_half_float(val : Double) -> Int {
  let v = @math3d.MathUtils::clamp(val, -65504.0, 65504.0)
  let f = Float::from_double(v).reinterpret_as_uint()
  let e = ((f >> 23) & 0x1FFU).reinterpret_as_int()
  (
    half_tables.base_table[e] +
    ((f & 0x007FFFFFU) >> half_tables.shift_table[e])
  ).reinterpret_as_int()
}

///| 半精度位模式(0..65535)→ 单精度值(r186 fromHalfFloat)
pub fn from_half_float(val : Int) -> Double {
  let m = val >> 10
  let bits = half_tables.mantissa_table[
      half_tables.offset_table[m] + (val & 0x3FF)
    ] +
    half_tables.exponent_table[m]
  Float::reinterpret_from_uint(bits).to_double()
}
