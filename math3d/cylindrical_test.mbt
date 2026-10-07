///|
test "Cylindrical set_from_vector3(theta 自 +Z 起算、绕 +Y)" {
  // (1,5,1):radius=√(1²+1²)=√2、theta=atan2(1,1)=π/4、y=5
  let c = @math3d.Cylindrical::set_from_vector3(
    @math3d.Vector3::new(1.0, 5.0, 1.0),
  )
  debug_inspect((c.radius - 1.4142135623730951).abs() < 1.0e-15, content="true")
  debug_inspect((c.theta - 0.7853981633974483).abs() < 1.0e-15, content="true")
  debug_inspect(c.y == 5.0, content="true")
  // (-1,0,1):theta=atan2(-1,1)=-π/4(+X 一侧为正角)
  let n = @math3d.Cylindrical::set_from_cartesian_coords(-1.0, 0.0, 1.0)
  debug_inspect((n.theta + 0.7853981633974483).abs() < 1.0e-15, content="true")
  debug_inspect(
    (n.radius - 1.4142135623730951).abs() < 1.0e-15 && n.y == 0.0,
    content="true",
  )
  // 纯 +Z:theta=0(自 +Z 起算的零角)
  let z = @math3d.Cylindrical::set_from_cartesian_coords(0.0, 2.0, 3.0)
  debug_inspect(z.radius == 3.0 && z.theta == 0.0 && z.y == 2.0, content="true")
  // 轴上点:r=0、theta=atan2(0,0)=0
  let on_axis = @math3d.Cylindrical::set_from_cartesian_coords(0.0, 7.0, 0.0)
  debug_inspect(
    on_axis.radius == 0.0 && on_axis.theta == 0.0 && on_axis.y == 7.0,
    content="true",
  )
}

///|
test "Cylindrical new/equals" {
  let a = @math3d.Cylindrical::new(2.0, 0.5, -1.0)
  debug_inspect(a.radius == 2.0 && a.theta == 0.5 && a.y == -1.0, content="true")
  debug_inspect(
    a.equals(@math3d.Cylindrical::new(2.0, 0.5, -1.0)),
    content="true",
  )
  debug_inspect(
    a.equals(@math3d.Cylindrical::new(2.0, 0.5, 1.0)),
    content="false",
  )
  // (0,-1,2):radius=2、theta=atan2(0,2)=0、y=-1,与 new(2,0,-1) 相等
  debug_inspect(
    @math3d.Cylindrical::set_from_cartesian_coords(0.0, -1.0, 2.0)
      .equals(@math3d.Cylindrical::new(2.0, 0.0, -1.0)),
    content="true",
  )
}
