// three.js SphericalHarmonics3 迁移:三阶球谐(9 组 Vector3 系数),
// 不可变风格,运算返回新实例;消费方为未来 lights/LightProbe,本批只做
// 数据结构与求值(规划 §2.1:SH3→lights/LightProbe 反向绑定)。
// 命名记档:旧版 eval() 在 r186 已更名 getAt(),本迁从 r186 现名
// get_at/get_irradiance_at(前两阶常量表 0.282095/0.488603* 照抄);
// getBasisAt 返回新数组(r186 写入调用方数组);copy/clone 由 set 与
// 结构复制承担,不单列;from_array 要求 array ≥ offset+27 个元素
// (不足越界显性报错,r186 会得到 undefined→NaN,此处更显性)。

///| 三阶球谐(9 组系数;coefficients[i] 按 band 排布
///| [1; y; z; x; xy; yz; 3zz-1; xz; xx-yy] 承载 RGB 系数)
pub(all) struct SphericalHarmonics3 {
  coefficients : Array[Vector3]
} derive(Debug)

pub extend SphericalHarmonics3 with Debug::{to_repr}

///| 构造(9 组零系数;three.js 构造默认)
pub fn SphericalHarmonics3::new() -> SphericalHarmonics3 {
  let coefficients : Array[Vector3] = []
  for _ in 0..<9 {
    coefficients.push(Vector3::zero())
  }
  { coefficients, }
}

///| 所有系数归零(three.js zero)
pub fn SphericalHarmonics3::zero() -> SphericalHarmonics3 {
  SphericalHarmonics3::new()
}

///| 以 9 组系数设置(逐组复制入新数组,three.js set 同式;
///| 源数组后续增删不影响本实例;不可变风格下不读 self,
///| 与 from_array 同为静态构造面)
pub fn SphericalHarmonics3::set(
  coefficients : Array[Vector3],
) -> SphericalHarmonics3 {
  let copied : Array[Vector3] = []
  for i in 0..<9 {
    copied.push(coefficients[i])
  }
  { coefficients: copied, }
}

///| 求方向辐射量(normal 假定单位向量;three.js getAt 同式)
pub fn SphericalHarmonics3::get_at(
  self : SphericalHarmonics3,
  normal : Vector3,
) -> Vector3 {
  let x = normal.x
  let y = normal.y
  let z = normal.z
  let coeff = self.coefficients
  // band 0
  let mut target = coeff[0].multiply_scalar(0.282095)
  // band 1
  target = target.add(coeff[1].multiply_scalar(0.488603 * y))
  target = target.add(coeff[2].multiply_scalar(0.488603 * z))
  target = target.add(coeff[3].multiply_scalar(0.488603 * x))
  // band 2
  target = target.add(coeff[4].multiply_scalar(1.092548 * (x * y)))
  target = target.add(coeff[5].multiply_scalar(1.092548 * (y * z)))
  target = target.add(coeff[6].multiply_scalar(0.315392 * (3.0 * z * z - 1.0)))
  target = target.add(coeff[7].multiply_scalar(1.092548 * (x * z)))
  target = target.add(coeff[8].multiply_scalar(0.546274 * (x * x - y * y)))
  target
}

///| 求方向辐照度(辐射与余弦瓣卷积;three.js getIrradianceAt 同式,
///| band0 π*0.282095=0.886227、band1 2*(2π/3)*0.488603、
///| band2 (π/4)*1.092548 家族常量照抄)
pub fn SphericalHarmonics3::get_irradiance_at(
  self : SphericalHarmonics3,
  normal : Vector3,
) -> Vector3 {
  let x = normal.x
  let y = normal.y
  let z = normal.z
  let coeff = self.coefficients
  // band 0(π * 0.282095)
  let mut target = coeff[0].multiply_scalar(0.886227)
  // band 1(2 * (2π/3) * 0.488603)
  target = target.add(coeff[1].multiply_scalar(2.0 * 0.511664 * y))
  target = target.add(coeff[2].multiply_scalar(2.0 * 0.511664 * z))
  target = target.add(coeff[3].multiply_scalar(2.0 * 0.511664 * x))
  // band 2((π/4) * 1.092548 家族)
  target = target.add(coeff[4].multiply_scalar(2.0 * 0.429043 * x * y))
  target = target.add(coeff[5].multiply_scalar(2.0 * 0.429043 * y * z))
  target = target.add(coeff[6].multiply_scalar(0.743125 * z * z - 0.247708))
  target = target.add(coeff[7].multiply_scalar(2.0 * 0.429043 * x * z))
  target = target.add(coeff[8].multiply_scalar(0.429043 * (x * x - y * y)))
  target
}

///| 加另一组 SH(逐系数相加)
pub fn SphericalHarmonics3::add(
  self : SphericalHarmonics3,
  sh : SphericalHarmonics3,
) -> SphericalHarmonics3 {
  let out : Array[Vector3] = []
  for i in 0..<9 {
    out.push(self.coefficients[i].add(sh.coefficients[i]))
  }
  { coefficients: out, }
}

///| 一次完成 add+scale(逐系数加 sh*s;three.js addScaledSH)
pub fn SphericalHarmonics3::add_scaled_sh(
  self : SphericalHarmonics3,
  sh : SphericalHarmonics3,
  s : Double,
) -> SphericalHarmonics3 {
  let out : Array[Vector3] = []
  for i in 0..<9 {
    out.push(self.coefficients[i].add(sh.coefficients[i].multiply_scalar(s)))
  }
  { coefficients: out, }
}

///| 整体缩放
pub fn SphericalHarmonics3::scale(
  self : SphericalHarmonics3,
  s : Double,
) -> SphericalHarmonics3 {
  let out : Array[Vector3] = []
  for i in 0..<9 {
    out.push(self.coefficients[i].multiply_scalar(s))
  }
  { coefficients: out, }
}

///| 与另一组 SH 按系数线性插值
pub fn SphericalHarmonics3::lerp(
  self : SphericalHarmonics3,
  sh : SphericalHarmonics3,
  alpha : Double,
) -> SphericalHarmonics3 {
  let out : Array[Vector3] = []
  for i in 0..<9 {
    out.push(self.coefficients[i].lerp(sh.coefficients[i], alpha))
  }
  { coefficients: out, }
}

///| 逐系数相等(精确)
pub fn SphericalHarmonics3::equals(
  self : SphericalHarmonics3,
  other : SphericalHarmonics3,
) -> Bool {
  for i in 0..<9 {
    if !(self.coefficients[i].equals(other.coefficients[i])) {
      return false
    }
  }
  true
}

///| 从扁平数组读取(offset 起连续 27 个数,每组 3 个;
///| three.js fromArray 同式)
pub fn SphericalHarmonics3::from_array(
  array : Array[Double],
  offset : Int,
) -> SphericalHarmonics3 {
  let coefficients : Array[Vector3] = []
  for i in 0..<9 {
    let j = offset + i * 3
    coefficients.push(Vector3::new(array[j], array[j + 1], array[j + 2]))
  }
  { coefficients, }
}

///| 展平输出 27 个数(three.js toArray 不带目标数组的用法)
pub fn SphericalHarmonics3::to_array(self : SphericalHarmonics3) -> Array[Double] {
  let out : Array[Double] = []
  for i in 0..<9 {
    out.push(self.coefficients[i].x)
    out.push(self.coefficients[i].y)
    out.push(self.coefficients[i].z)
  }
  out
}

///| 方向的 SH 基 9 项(static getBasisAt 同式;返回新数组,
///| r186 为写入调用方数组)
pub fn SphericalHarmonics3::get_basis_at(normal : Vector3) -> Array[Double] {
  let x = normal.x
  let y = normal.y
  let z = normal.z
  [
    0.282095,
    0.488603 * y,
    0.488603 * z,
    0.488603 * x,
    1.092548 * x * y,
    1.092548 * y * z,
    0.315392 * (3.0 * z * z - 1.0),
    1.092548 * x * z,
    0.546274 * (x * x - y * y),
  ]
}
