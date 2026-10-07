///| 仅第 i 组系数非零的测试夹具
fn sh3_only(i : Int, v : @math3d.Vector3) -> @math3d.SphericalHarmonics3 {
  let cs : Array[@math3d.Vector3] = []
  for j in 0..<9 {
    cs.push(if j == i { v } else { @math3d.Vector3::zero() })
  }
  @math3d.SphericalHarmonics3::set(cs)
}

///|
test "SphericalHarmonics3 构造/zero/set/equals(含源数组隔离)" {
  let sh = @math3d.SphericalHarmonics3::new()
  debug_inspect(sh.coefficients.length() == 9, content="true")
  let mut all_zero = true
  for i in 0..<9 {
    if !(sh.coefficients[i].equals(@math3d.Vector3::zero())) {
      all_zero = false
    }
  }
  debug_inspect(all_zero, content="true")
  // set 逐组复制
  let coeffs : Array[@math3d.Vector3] = []
  for i in 0..<9 {
    coeffs.push(@math3d.Vector3::new(i.to_double(), 0.0, 0.0))
  }
  let s = @math3d.SphericalHarmonics3::set(coeffs)
  debug_inspect(s.coefficients[5].x == 5.0, content="true")
  debug_inspect(s.equals(@math3d.SphericalHarmonics3::set(coeffs)), content="true")
  // 源数组后续增删不影响已设置的 SH(set 复制入新数组)
  coeffs.push(@math3d.Vector3::unit_x())
  debug_inspect(s.coefficients.length() == 9, content="true")
  debug_inspect(!s.equals(@math3d.SphericalHarmonics3::new()), content="true")
  // zero:全部归零
  let z = @math3d.SphericalHarmonics3::zero()
  let mut zeroed = true
  for i in 0..<9 {
    if !(z.coefficients[i].equals(@math3d.Vector3::zero())) {
      zeroed = false
    }
  }
  debug_inspect(zeroed, content="true")
}

///|
test "SphericalHarmonics3 add/scale/add_scaled_sh/lerp" {
  let a = sh3_only(0, @math3d.Vector3::new(1.0, 1.0, 1.0))
    .add(sh3_only(4, @math3d.Vector3::new(2.0, 0.0, 0.0)))
  debug_inspect(
    a.coefficients[0].x == 1.0 &&
    a.coefficients[0].y == 1.0 &&
    a.coefficients[0].z == 1.0,
    content="true",
  )
  debug_inspect(
    a.coefficients[4].x == 2.0 && a.coefficients[4].y == 0.0,
    content="true",
  )
  debug_inspect(a.coefficients[7].equals(@math3d.Vector3::zero()), content="true")
  // scale:逐系数乘
  let sc = a.scale(2.0)
  debug_inspect(sc.coefficients[0].x == 2.0 && sc.coefficients[0].z == 2.0, content="true")
  debug_inspect(sc.coefficients[4].x == 4.0, content="true")
  // add_scaled_sh = add + scale 一次完成:(c0)+2*(0.5,0,0.25)
  let as2 = a.add_scaled_sh(sh3_only(0, @math3d.Vector3::new(0.5, 0.0, 0.25)), 2.0)
  debug_inspect(
    as2.coefficients[0].x == 2.0 &&
    as2.coefficients[0].y == 1.0 &&
    as2.coefficients[0].z == 1.5,
    content="true",
  )
  // lerp:a 向 b 插 0.5
  let lp = a.lerp(sh3_only(0, @math3d.Vector3::new(3.0, 3.0, 3.0)), 0.5)
  debug_inspect(
    lp.coefficients[0].x == 2.0 &&
    lp.coefficients[0].y == 2.0 &&
    lp.coefficients[0].z == 2.0,
    content="true",
  )
  debug_inspect(lp.coefficients[4].x == 1.0, content="true")
}

///|
test "SphericalHarmonics3 get_at 前两阶手算对拍" {
  // band 0:0.282095*c0(乘 1/0.5/0.25 皆为二进制精确缩放)
  let b0 = sh3_only(0, @math3d.Vector3::new(1.0, 0.5, 0.25))
    .get_at(@math3d.Vector3::unit_x())
  debug_inspect(
    b0.x == 0.282095 && b0.y == 0.1410475 && b0.z == 0.07052375,
    content="true",
  )
  // band 1(法线 +Y 走 coeff[1] 槽):0.488603*y*c1
  let b1y = sh3_only(1, @math3d.Vector3::new(1.0, 0.0, 0.0))
    .get_at(@math3d.Vector3::unit_y())
  debug_inspect(b1y.x == 0.488603 && b1y.y == 0.0 && b1y.z == 0.0, content="true")
  // band 1(法线 +X 走 coeff[3] 槽):0.488603*x*c3
  let b1x = sh3_only(3, @math3d.Vector3::new(0.0, 1.0, 0.0))
    .get_at(@math3d.Vector3::unit_x())
  debug_inspect(b1x.x == 0.0 && b1x.y == 0.488603 && b1x.z == 0.0, content="true")
  // band 2(coeff[8] 槽:0.546274*(x²-y²),法线 +X 时为 1)
  let b2x = sh3_only(8, @math3d.Vector3::new(1.0, 1.0, 1.0))
    .get_at(@math3d.Vector3::unit_x())
  debug_inspect(
    b2x.x == 0.546274 && b2x.y == 0.546274 && b2x.z == 0.546274,
    content="true",
  )
  // band 2(coeff[6] 槽:0.315392*(3z²-1),法线 +Z 时为 2 → 0.630784)
  let b2z = sh3_only(6, @math3d.Vector3::new(1.0, 0.0, 0.0))
    .get_at(@math3d.Vector3::unit_z())
  debug_inspect(b2z.x == 0.630784 && b2z.y == 0.0 && b2z.z == 0.0, content="true")
}

///|
test "SphericalHarmonics3 get_at 线性对称性(add/scale 与求值可交换)" {
  // 单位法线 (0.6,0.64,0.48):0.36+0.4096+0.2304=1
  let n = @math3d.Vector3::new(0.6, 0.64, 0.48)
  let s1 = sh3_only(1, @math3d.Vector3::new(1.0, 2.0, 3.0))
  let s2 = sh3_only(7, @math3d.Vector3::new(-0.5, 0.1, 2.0))
  // get_at(sh1+sh2, n) == get_at(sh1,n)+get_at(sh2,n)
  let sum = s1.add(s2).get_at(n)
  let parts = s1.get_at(n).add(s2.get_at(n))
  debug_inspect(
    (sum.x - parts.x).abs() < 1.0e-12 &&
    (sum.y - parts.y).abs() < 1.0e-12 &&
    (sum.z - parts.z).abs() < 1.0e-12,
    content="true",
  )
  // get_at(sh*s, n) == get_at(sh,n)*s
  let scaled = s1.scale(2.5).get_at(n)
  let direct = s1.get_at(n).multiply_scalar(2.5)
  debug_inspect(
    (scaled.x - direct.x).abs() < 1.0e-12 &&
    (scaled.y - direct.y).abs() < 1.0e-12 &&
    (scaled.z - direct.z).abs() < 1.0e-12,
    content="true",
  )
}

///|
test "SphericalHarmonics3 get_irradiance_at 手算对拍" {
  // band 0:π*0.282095=0.886227
  let e0 = sh3_only(0, @math3d.Vector3::new(1.0, 0.0, 0.0))
    .get_irradiance_at(@math3d.Vector3::unit_y())
  debug_inspect(e0.x == 0.886227 && e0.y == 0.0 && e0.z == 0.0, content="true")
  // band 1(法线 +Y):2*0.511664=1.023328
  let e1 = sh3_only(1, @math3d.Vector3::new(1.0, 0.0, 0.0))
    .get_irradiance_at(@math3d.Vector3::unit_y())
  debug_inspect(e1.x == 1.023328 && e1.y == 0.0 && e1.z == 0.0, content="true")
  // band 2(coeff[6] 槽、法线 +Z):0.743125*1-0.247708=0.495417
  // (十位常数,减法留容差)
  let e6 = sh3_only(6, @math3d.Vector3::new(1.0, 0.0, 0.0))
    .get_irradiance_at(@math3d.Vector3::unit_z())
  debug_inspect((e6.x - 0.495417).abs() < 1.0e-12 && e6.y == 0.0, content="true")
}

///|
test "SphericalHarmonics3 get_basis_at(法线 +Y 手算)" {
  let b = @math3d.SphericalHarmonics3::get_basis_at(@math3d.Vector3::unit_y())
  debug_inspect(b.length() == 9, content="true")
  debug_inspect(b[0] == 0.282095, content="true")
  debug_inspect(b[1] == 0.488603, content="true") // 0.488603*y
  debug_inspect(b[2] == 0.0 && b[3] == 0.0, content="true") // z=x=0
  debug_inspect(b[4] == 0.0 && b[5] == 0.0 && b[7] == 0.0, content="true") // 含 x/z 项
  debug_inspect(b[6] == -0.315392, content="true") // 0.315392*(3*0-1)
  debug_inspect(b[8] == -0.546274, content="true") // 0.546274*(x²-y²)=0.546274*(0-1)
  // 与 get_at 一致性:Σ basis[i]*coeff[i] == get_at(n)(同累加序,容差锁)
  let n = @math3d.Vector3::new(0.6, 0.64, 0.48)
  let sh = sh3_only(4, @math3d.Vector3::new(0.7, -1.2, 2.4))
    .add(sh3_only(6, @math3d.Vector3::new(1.0, 0.5, -0.25)))
  let v = sh.get_at(n)
  let basis = @math3d.SphericalHarmonics3::get_basis_at(n)
  let mut acc = sh.coefficients[0].multiply_scalar(basis[0])
  for i in 1..<9 {
    acc = acc.add(sh.coefficients[i].multiply_scalar(basis[i]))
  }
  debug_inspect(
    (v.x - acc.x).abs() < 1.0e-12 &&
    (v.y - acc.y).abs() < 1.0e-12 &&
    (v.z - acc.z).abs() < 1.0e-12,
    content="true",
  )
}

///|
test "SphericalHarmonics3 from_array/to_array(含 offset 回环)" {
  let flat : Array[Double] = []
  for i in 0..<30 {
    flat.push(i.to_double())
  }
  let sh = @math3d.SphericalHarmonics3::from_array(flat, 3)
  debug_inspect(
    sh.coefficients[0].x == 3.0 &&
    sh.coefficients[0].y == 4.0 &&
    sh.coefficients[0].z == 5.0,
    content="true",
  )
  debug_inspect(
    sh.coefficients[8].x == 27.0 &&
    sh.coefficients[8].y == 28.0 &&
    sh.coefficients[8].z == 29.0,
    content="true",
  )
  // 回环:to_array → from_array(offset 0) 系数一致
  let arr = sh.to_array()
  debug_inspect(arr.length() == 27, content="true")
  debug_inspect(arr[0] == 3.0 && arr[26] == 29.0, content="true")
  debug_inspect(
    @math3d.SphericalHarmonics3::from_array(arr, 0).equals(sh),
    content="true",
  )
}
