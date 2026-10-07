// extras 包曲线族测试(Line/Bezier/Spline/Ellipse/Arc):采样点与
// threejs-ref build/three.cjs 同构造 getPoint/getPointAt/getTangentAt/
// getLength/getPoints/getSpacedPoints 实跑输出对拍(1e-9 容差),
// 弧长参数化语义(非均匀 t 下 getPointAt(0.5)≠getPoint(0.5))单点锁。
// 基准值由 node 实跑取 17 位有效数字。

///| Vector2 全分量近似
fn v2close(p : @math3d.Vector2, x : Double, y : Double) -> Bool {
  tclose(p.x, x) && tclose(p.y, y)
}

///| Vector3 全分量近似
fn v3close(p : @math3d.Vector3, x : Double, y : Double, z : Double) -> Bool {
  tclose(p.x, x) && tclose(p.y, y) && tclose(p.z, z)
}

test "LineCurve:t 采样与长度/切向(r186 实跑对拍)" {
  let c = @extras.LineCurve::new(
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(10.0, 10.0),
  )
  debug_inspect(v2close(c.get_point(0.0), 0.0, 0.0), content="true")
  debug_inspect(v2close(c.get_point(0.25), 2.5, 2.5), content="true")
  debug_inspect(v2close(c.get_point(0.5), 5.0, 5.0), content="true")
  debug_inspect(v2close(c.get_point(1.0), 10.0, 10.0), content="true")
  // 总长 14.142135623730976
  debug_inspect(tclose(c.get_length(), 14.142135623730976), content="true")
  // 切向覆写:恒 (v2−v1)/|v2−v1|
  debug_inspect(
    v2close(c.get_tangent(0.3), 0.70710678118654746, 0.70710678118654746),
    content="true",
  )
  debug_inspect(
    v2close(c.get_tangent_at(0.7), 0.70710678118654746, 0.70710678118654746),
    content="true",
  )
  // 覆写的 get_point_at:直线弧长参数化恒等
  debug_inspect(v2close(c.get_point_at(0.6), 6.0, 6.0), content="true")
}

test "LineCurve3:t 采样与 get_lengths(200) 弧长表(r186 实跑对拍)" {
  let c = @extras.LineCurve3::new(
    @math3d.Vector3::new(1.0, 2.0, 3.0),
    @math3d.Vector3::new(4.0, 6.0, 3.0),
  )
  debug_inspect(v3close(c.get_point(0.0), 1.0, 2.0, 3.0), content="true")
  debug_inspect(v3close(c.get_point(0.25), 1.75, 3.0, 3.0), content="true")
  debug_inspect(v3close(c.get_point(0.5), 2.5, 4.0, 3.0), content="true")
  debug_inspect(v3close(c.get_point(1.0), 4.0, 6.0, 3.0), content="true")
  // 弧长表末三元素(累积浮点和与 three.cjs 一致:4.9500000000000028,
  // 4.9750000000000032, 5.0000000000000027)
  let lens = c.get_lengths(200)
  debug_inspect(lens.length(), content="201")
  debug_inspect(lens[0], content="0")
  debug_inspect(
    tclose(lens[198], 4.9500000000000028) &&
    tclose(lens[199], 4.9750000000000032) &&
    tclose(lens[200], 5.0000000000000027),
    content="true",
  )
  // 直线总长解析值 = 5(离散弦长在浮点累积下 5.000000000000003)
  debug_inspect(tclose(c.get_length(), 5.0000000000000027), content="true")
}

test "QuadraticBezierCurve(2D/3D):t 采样(r186 实跑对拍)" {
  let q2 = @extras.QuadraticBezierCurve::new(
    @math3d.Vector2::new(-10.0, 0.0),
    @math3d.Vector2::new(20.0, 15.0),
    @math3d.Vector2::new(10.0, 0.0),
  )
  debug_inspect(v2close(q2.get_point(0.0), -10.0, 0.0), content="true")
  debug_inspect(
    v2close(q2.get_point(0.3), 4.4000000000000004, 6.2999999999999998),
    content="true",
  )
  debug_inspect(v2close(q2.get_point(0.5), 10.0, 7.5), content="true")
  debug_inspect(v2close(q2.get_point(1.0), 10.0, 0.0), content="true")
  let q3 = @extras.QuadraticBezierCurve3::new(
    @math3d.Vector3::new(-10.0, 0.0, 5.0),
    @math3d.Vector3::new(20.0, 15.0, -3.0),
    @math3d.Vector3::new(10.0, 0.0, 2.0),
  )
  debug_inspect(v3close(q3.get_point(0.0), -10.0, 0.0, 5.0), content="true")
  debug_inspect(
    v3close(q3.get_point(0.3), 4.4000000000000004, 6.2999999999999998, 1.3699999999999997),
    content="true",
  )
  debug_inspect(
    v3close(q3.get_point(0.7), 12.399999999999999, 6.3000000000000007, 0.16999999999999982),
    content="true",
  )
  debug_inspect(v3close(q3.get_point(1.0), 10.0, 0.0, 2.0), content="true")
}

test "CubicBezierCurve(2D/3D):t 采样与 getPoints(r186 实跑对拍)" {
  let c2 = @extras.CubicBezierCurve::new(
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(-5.0, 15.0),
    @math3d.Vector2::new(20.0, 15.0),
    @math3d.Vector2::new(10.0, 0.0),
  )
  debug_inspect(v2close(c2.get_point(0.0), 0.0, 0.0), content="true")
  debug_inspect(v2close(c2.get_point(0.25), 0.859375, 8.4375), content="true")
  debug_inspect(v2close(c2.get_point(0.5), 6.875, 11.25), content="true")
  debug_inspect(v2close(c2.get_point(0.75), 11.953125, 8.4375), content="true")
  debug_inspect(v2close(c2.get_point(1.0), 10.0, 0.0), content="true")
  // getPoints(4) 均匀 t 采样
  let pts = c2.get_points(4)
  debug_inspect(pts.length(), content="5")
  debug_inspect(v2close(pts[1], 0.859375, 8.4375), content="true")
  debug_inspect(v2close(pts[4], 10.0, 0.0), content="true")
  // getSpacedPoints(4) 等弧长采样(three.cjs 实跑)
  let sp = c2.get_spaced_points(4)
  debug_inspect(sp.length(), content="5")
  debug_inspect(
    v2close(sp[1], 0.23360521392787467, 7.4957730786685826),
    content="true",
  )
  debug_inspect(
    v2close(sp[2], 6.5977798764053031, 11.245008494936030),
    content="true",
  )
  debug_inspect(
    v2close(sp[3], 12.321614585173407, 7.1895502963283082),
    content="true",
  )
  let c3 = @extras.CubicBezierCurve3::new(
    @math3d.Vector3::new(0.0, 0.0, 0.0),
    @math3d.Vector3::new(-5.0, 15.0, 2.0),
    @math3d.Vector3::new(20.0, 15.0, -2.0),
    @math3d.Vector3::new(10.0, 0.0, 1.0),
  )
  debug_inspect(v3close(c3.get_point(0.0), 0.0, 0.0, 0.0), content="true")
  debug_inspect(
    v3close(c3.get_point(0.4), 4.2400000000000002, 10.799999999999997, 0.35199999999999992),
    content="true",
  )
  debug_inspect(v3close(c3.get_point(1.0), 10.0, 0.0, 1.0), content="true")
  // 弧长参数化:非均匀 t 下 getPointAt(0.5) ≠ getPoint(0.5) 语义锁
  debug_inspect(
    v3close(c3.get_point_at(0.5), 6.6206116969704851, 11.245795125865786, 0.14687809462911394),
    content="true",
  )
  debug_inspect(
    v3close(c3.get_point(0.5), 6.875, 11.25, 0.125),
    content="true",
  )
  // 等距切向与总长(three.cjs 实跑)
  debug_inspect(
    v3close(c3.get_tangent_at(0.3), 0.66765521083771462, 0.74394093753741486, -0.028078477472955304),
    content="true",
  )
  debug_inspect(tclose(c3.get_length(), 31.011250526942828), content="true")
}

test "SplineCurve:2D Catmull-Rom 采样与长度(r186 实跑对拍)" {
  let s = @extras.SplineCurve::new([
    @math3d.Vector2::new(-10.0, 0.0),
    @math3d.Vector2::new(-5.0, 5.0),
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(5.0, -5.0),
    @math3d.Vector2::new(10.0, 0.0),
  ])
  debug_inspect(v2close(s.get_point(0.0), -10.0, 0.0), content="true")
  debug_inspect(
    v2close(s.get_point(0.3), -4.0, 4.6400000000000006),
    content="true",
  )
  debug_inspect(v2close(s.get_point(0.5), 0.0, 0.0), content="true")
  debug_inspect(v2close(s.get_point(0.75), 5.0, -5.0), content="true")
  debug_inspect(v2close(s.get_point(1.0), 10.0, 0.0), content="true")
  debug_inspect(tclose(s.get_length(), 28.876950901868135), content="true")
}

test "EllipseCurve:角度域/翻转/旋转(r186 实跑对拍)" {
  // 非圆半径 + aRotation
  let e = @extras.EllipseCurve::new(
    a_x=1.0,
    a_y=2.0,
    x_radius=10.0,
    y_radius=5.0,
    a_start_angle=0.0,
    a_end_angle=3.141592653589793,
    a_clockwise=false,
    a_rotation=0.5235987755982988,
  )
  debug_inspect(
    v2close(e.get_point(0.0), 9.6602540378443873, 6.9999999999999991),
    content="true",
  )
  debug_inspect(
    v2close(e.get_point(0.25), 5.3559574039915772, 8.5973960844117094),
    content="true",
  )
  debug_inspect(
    v2close(e.get_point(0.5), -1.4999999999999991, 6.3301270189221936),
    content="true",
  )
  debug_inspect(
    v2close(e.get_point(1.0), -7.6602540378443873, -2.9999999999999991),
    content="true",
  )
  // aClockwise 翻转:π/2 → π 顺时针即扫 −3π/2
  let cw = @extras.EllipseCurve::new(
    a_x=0.0,
    a_y=0.0,
    x_radius=10.0,
    y_radius=10.0,
    a_start_angle=1.5707963267948966,
    a_end_angle=3.141592653589793,
    a_clockwise=true,
  )
  debug_inspect(
    v2close(cw.get_point(0.0), 6.1232339957367663e-16, 10.0),
    content="true",
  )
  debug_inspect(
    v2close(cw.get_point(0.5), 7.0710678118654755, -7.0710678118654746),
    content="true",
  )
  debug_inspect(
    v2close(cw.get_point(1.0), -10.0, -1.2246467991473533e-15),
    content="true",
  )
  // 整圆离散弧长(200 段弦长,three.cjs 实跑 25.131707698913132;
  // 解析 2π·4=25.132741228718345,离散略短属预期)
  let full = @extras.EllipseCurve::new(
    a_x=0.0,
    a_y=0.0,
    x_radius=4.0,
    y_radius=4.0,
    a_start_angle=0.0,
    a_end_angle=6.283185307179586,
  )
  debug_inspect(v2close(full.get_point(0.25), 2.4492935982947064e-16, 4.0), content="true")
  debug_inspect(tclose(full.get_length(), 25.131707698913132), content="true")
}

test "ArcCurve:圆弧薄壳(等半径特化)与 EllipseCurve 同值(r186 实跑对拍)" {
  let a = @extras.ArcCurve::new(
    a_x=2.0,
    a_y=3.0,
    a_radius=5.0,
    a_start_angle=0.0,
    a_end_angle=1.5707963267948966,
  )
  debug_inspect(v2close(a.get_point(0.0), 7.0, 3.0), content="true")
  debug_inspect(
    v2close(a.get_point(0.5), 5.5355339059327378, 6.5355339059327378),
    content="true",
  )
  debug_inspect(
    v2close(a.get_point(1.0), 2.0000000000000004, 8.0),
    content="true",
  )
  // 与等半径 EllipseCurve 完全同值
  let e = @extras.EllipseCurve::new(
    a_x=2.0,
    a_y=3.0,
    x_radius=5.0,
    y_radius=5.0,
    a_start_angle=0.0,
    a_end_angle=1.5707963267948966,
  )
  debug_inspect(a.get_point(0.5).equals(e.get_point(0.5)), content="true")
}

test "Curve 算法面:get_uto_t_mapping 的 distance 参路径与二分插值手算" {
  // 直线 (1,2,3)→(4,6,3),get_lengths(4) = [0,1.25,2.5,3.75,5]
  let c = @extras.LineCurve3::new(
    @math3d.Vector3::new(1.0, 2.0, 3.0),
    @math3d.Vector3::new(4.0, 6.0, 3.0),
  )
  let lens = c.get_lengths(4)
  debug_inspect(lens.length(), content="5")
  debug_inspect(tclose(lens[4], 5.0), content="true")
  // 命中表值:目标 2.5 = lens[2] → t = 2/4 = 0.5(distance 路径)
  debug_inspect(tclose(c.get_uto_t_mapping(0.0, Some(2.5)), 0.5), content="true")
  // 段内插值:目标 1.875 → i=1,fraction=0.5 → t=(1.5)/4=0.375(distance 路径)
  debug_inspect(
    tclose(c.get_uto_t_mapping(0.0, Some(1.875)), 0.375),
    content="true",
  )
  // distance=None 回落 u 分支:u=0.5 → 目标 2.5 → t=0.5(直线恒等)
  debug_inspect(tclose(c.get_uto_t_mapping(0.5, None), 0.5), content="true")
  // 非均匀曲线:Cubic3 的 get_point_at(0.5) 对应 t=0.49033347800773702
  // (three.cjs 实跑;弧长参数化下中点参数 ≠ 0.5,与 getPoint(0.5) 不等)
  let c3 = @extras.CubicBezierCurve3::new(
    @math3d.Vector3::new(0.0, 0.0, 0.0),
    @math3d.Vector3::new(-5.0, 15.0, 2.0),
    @math3d.Vector3::new(20.0, 15.0, -2.0),
    @math3d.Vector3::new(10.0, 0.0, 1.0),
  )
  debug_inspect(
    tclose(c3.get_uto_t_mapping(0.5, None), 0.49033347800773702),
    content="true",
  )
  debug_inspect(
    !(tclose(c3.get_uto_t_mapping(0.5, None), 0.5)),
    content="true",
  )
}
