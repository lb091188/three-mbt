///|
test "Spherical set_from_vector3(轴向/半径/零向量)" {
  // +X:radius=1、theta=atan2(1,0)=π/2、phi=acos(0)=π/2
  let sx = @math3d.Spherical::set_from_vector3(@math3d.Vector3::unit_x())
  debug_inspect(sx.radius == 1.0, content="true")
  debug_inspect((sx.theta - 1.5707963267948966).abs() < 1.0e-15, content="true")
  debug_inspect((sx.phi - 1.5707963267948966).abs() < 1.0e-15, content="true")
  // +Y(北极点):theta=0、phi=0
  let sy = @math3d.Spherical::set_from_vector3(@math3d.Vector3::unit_y())
  debug_inspect(sy.radius == 1.0 && sy.theta == 0.0 && sy.phi == 0.0, content="true")
  // -Z:r=2、theta=atan2(0,-2)=π、phi=π/2
  let sz = @math3d.Spherical::set_from_vector3(
    @math3d.Vector3::new(0.0, 0.0, -2.0),
  )
  debug_inspect(sz.radius == 2.0, content="true")
  debug_inspect((sz.theta - 3.141592653589793).abs() < 1.0e-15, content="true")
  debug_inspect((sz.phi - 1.5707963267948966).abs() < 1.0e-15, content="true")
  // (3,4,0):r=5、theta=π/2、phi=acos(4/5)=0.6435011087932843…
  let s5 = @math3d.Spherical::set_from_cartesian_coords(3.0, 4.0, 0.0)
  debug_inspect(s5.radius == 5.0, content="true")
  debug_inspect((s5.theta - 1.5707963267948966).abs() < 1.0e-15, content="true")
  debug_inspect((s5.phi - 0.6435011087932843).abs() < 1.0e-15, content="true")
  // 零向量:r=0、phi=theta=0(避开 acos(0/0)=NaN 分支)
  let s0 = @math3d.Spherical::set_from_vector3(@math3d.Vector3::zero())
  debug_inspect(s0.radius == 0.0 && s0.phi == 0.0 && s0.theta == 0.0, content="true")
}

///|
test "Spherical make_safe(两极/越界钳制)" {
  // phi=0 → 钳到 1e-6;其余分量不动
  let lo = @math3d.Spherical::new(1.0, 0.0, 0.5).make_safe()
  debug_inspect(lo.phi == 0.000001, content="true")
  debug_inspect(lo.radius == 1.0 && lo.theta == 0.5, content="true")
  // phi=π → 钳到 π-1e-6
  let hi = @math3d.Spherical::new(1.0, 3.141592653589793, 0.0).make_safe()
  debug_inspect((hi.phi - 3.141591653589793).abs() < 1.0e-15, content="true")
  // 区间内不动
  let mid = @math3d.Spherical::new(2.0, 1.0, 1.0).make_safe()
  debug_inspect(mid.phi == 1.0 && mid.radius == 2.0 && mid.theta == 1.0, content="true")
  // 负越界也钳回下界
  let neg = @math3d.Spherical::new(1.0, -1.0, 0.0).make_safe()
  debug_inspect(neg.phi == 0.000001, content="true")
}

///|
test "Spherical equals/to_string" {
  let a = @math3d.Spherical::new(1.0, 0.5, 0.25)
  debug_inspect(a.equals(@math3d.Spherical::new(1.0, 0.5, 0.25)), content="true")
  debug_inspect(a.equals(@math3d.Spherical::new(1.0, 0.5, 0.5)), content="false")
  debug_inspect(
    a.equals(@math3d.Spherical::set_from_vector3(@math3d.Vector3::unit_y())),
    content="false",
  )
  debug_inspect(
    @math3d.Spherical::set_from_vector3(@math3d.Vector3::unit_y())
      .equals(@math3d.Spherical::new(1.0, 0.0, 0.0)),
    content="true",
  )
  debug_inspect(
    a.to_string() == "Spherical(radius: 1, phi: 0.5, theta: 0.25)",
    content="true",
  )
}
