// CurvePath/Path/Shape/ShapePath 测试:与 threejs-ref build/three.cjs 同构造
// 实跑对拍(1e-9 容差,基准值 node 实跑 17 位有效数字);采样点数一致性
// 锁 CurvePath.getPoints 的类型分辨率(椭圆 divisions×2、直线 1、样条
// divisions×点数、其余 divisions,curve_divisions 默认 12)。

///| 点列与基准 (x,y) 序列全等(逐点 v2close)
fn pts_close(
  pts : Array[@math3d.Vector2],
  xs : Array[(Double, Double)],
) -> Bool {
  if pts.length() != xs.length() {
    return false
  }
  for i in 0..<pts.length() {
    if !v2close(pts[i], xs[i].0, xs[i].1) {
      return false
    }
  }
  true
}

///| 方形子路径(moveTo + 3×lineTo + 闭合 lineTo;wind<0 时反序 = CW)
fn square_sub_path(
  sp : @extras.ShapePath,
  cx : Double,
  cy : Double,
  s : Double,
  wind : Int,
) -> Unit {
  let pts : Array[(Double, Double)] = [
    (cx - s, cy - s),
    (cx + s, cy - s),
    (cx + s, cy + s),
    (cx - s, cy + s),
  ]
  let ordered = if wind < 0 {
    [pts[3], pts[2], pts[1], pts[0]]
  } else {
    pts
  }
  sp.move_to(ordered[0].0, ordered[0].1)
  for i in 1..<4 {
    sp.line_to(ordered[i].0, ordered[i].1)
  }
  sp.line_to(ordered[0].0, ordered[0].1)
}

test "CurvePath:多段混合 get_point/get_point_at/切向(r186 实跑对拍)" {
  let cp = @extras.CurvePath::new()
  cp.add(
    @extras.Curve2Ref::Line(
      @extras.LineCurve::new(
        @math3d.Vector2::new(0.0, 0.0),
        @math3d.Vector2::new(10.0, 0.0),
      ),
    ),
  )
  cp.add(
    @extras.Curve2Ref::QuadraticBezier(
      @extras.QuadraticBezierCurve::new(
        @math3d.Vector2::new(10.0, 0.0),
        @math3d.Vector2::new(20.0, 15.0),
        @math3d.Vector2::new(10.0, 20.0),
      ),
    ),
  )
  cp.add(
    @extras.Curve2Ref::Line(
      @extras.LineCurve::new(
        @math3d.Vector2::new(10.0, 20.0),
        @math3d.Vector2::new(0.0, 20.0),
      ),
    ),
  )
  // 总长 = 10 + 23.197… + 10(逐段 getLength 累加表)
  debug_inspect(tclose(cp.get_length(), 43.19701783588533), content="true")
  let cl = cp.get_curve_lengths()
  debug_inspect(
    tclose(cl[0], 10.0) &&
    tclose(cl[1], 33.19701783588533) &&
    tclose(cl[2], 43.19701783588533),
    content="true",
  )
  // get_point:全路径弧长定位(0.25 落在二次 Bézier 首段)
  debug_inspect(v2close(cp.get_point(0.0).unwrap(), 0.0, 0.0), content="true")
  debug_inspect(
    v2close(
      cp.get_point(0.25).unwrap(),
      10.438750327069645,
      0.6681975681486317,
    ),
    content="true",
  )
  debug_inspect(
    v2close(
      cp.get_point(0.5).unwrap(),
      14.812257501355594,
      10.468385224591813,
    ),
    content="true",
  )
  debug_inspect(
    v2close(
      cp.get_point(0.75).unwrap(),
      10.703832414442314,
      19.621401182728356,
    ),
    content="true",
  )
  debug_inspect(v2close(cp.get_point(1.0).unwrap(), 0.0, 20.0), content="true")
  // get_point_at:u→t 弧长映射后再 get_point
  debug_inspect(
    v2close(cp.get_point_at(0.1).unwrap(), 4.317053740209298, 0.0),
    content="true",
  )
  debug_inspect(
    v2close(
      cp.get_point_at(0.5).unwrap(),
      14.813642100098182,
      10.476236165088995,
    ),
    content="true",
  )
  debug_inspect(
    v2close(cp.get_point_at(0.9).unwrap(), 4.317053740209296, 20.0),
    content="true",
  )
  // 切向:±0.0001 差分近似
  debug_inspect(
    v2close(cp.get_tangent(0.5), 0.17396470993508523, 0.9847518873793549),
    content="true",
  )
}

test "CurvePath:get_points 逐段分辨率与去重/get_spaced_points(r186 实跑对拍)" {
  let cp = @extras.CurvePath::new()
  cp.add(
    @extras.Curve2Ref::Line(
      @extras.LineCurve::new(
        @math3d.Vector2::new(0.0, 0.0),
        @math3d.Vector2::new(10.0, 0.0),
      ),
    ),
  )
  cp.add(
    @extras.Curve2Ref::QuadraticBezier(
      @extras.QuadraticBezierCurve::new(
        @math3d.Vector2::new(10.0, 0.0),
        @math3d.Vector2::new(20.0, 15.0),
        @math3d.Vector2::new(10.0, 20.0),
      ),
    ),
  )
  cp.add(
    @extras.Curve2Ref::Line(
      @extras.LineCurve::new(
        @math3d.Vector2::new(10.0, 20.0),
        @math3d.Vector2::new(0.0, 20.0),
      ),
    ),
  )
  // 直线分辨率 1(2 点)+ Bézier 12(13 点,首点与直线末点重合去 1)
  // + 直线 1(2 点,首点去 1)= 15
  let pts = cp.get_points(12)
  debug_inspect(pts.length(), content="15")
  debug_inspect(
    pts_close(
      pts,
      [
        (0.0, 0.0),
        (10.0, 0.0),
        (11.527777777777777, 2.4305555555555554),
        (12.777777777777779, 4.722222222222222),
        (13.75, 6.875),
        (14.444444444444446, 8.888888888888889),
        (14.861111111111109, 10.763888888888889),
        (15.0, 12.5),
        (14.861111111111111, 14.097222222222225),
        (14.444444444444445, 15.555555555555557),
        (13.75, 16.875),
        (12.777777777777779, 18.055555555555557),
        (11.527777777777779, 19.097222222222221),
        (10.0, 20.0),
        (0.0, 20.0),
      ],
    ),
    content="true",
  )
  // 等距采样:全文路径 get_point 按 i/divisions
  let sp = cp.get_spaced_points(8)
  debug_inspect(
    pts_close(
      sp,
      [
        (0.0, 0.0),
        (5.399627229485667, 0.0),
        (10.438750327069645, 0.6681975681486317),
        (13.091184805351244, 5.36689481394585),
        (14.812257501355594, 10.468385224591813),
        (14.354814503336907, 15.769580679171902),
        (10.703832414442314, 19.621401182728356),
        (5.399627229485667, 20.0),
        (0.0, 20.0),
      ],
    ),
    content="true",
  )
}

test "CurvePath:auto_close 与 close_path(r186 实跑对拍)" {
  // autoClose:get_points 末点≠首点补首点;get_spaced_points 无条件补
  let cp = @extras.CurvePath::new()
  cp.add(
    @extras.Curve2Ref::Line(
      @extras.LineCurve::new(
        @math3d.Vector2::new(0.0, 0.0),
        @math3d.Vector2::new(10.0, 0.0),
      ),
    ),
  )
  cp.add(
    @extras.Curve2Ref::Line(
      @extras.LineCurve::new(
        @math3d.Vector2::new(10.0, 0.0),
        @math3d.Vector2::new(10.0, 10.0),
      ),
    ),
  )
  cp.auto_close = true
  debug_inspect(
    pts_close(
      cp.get_points(12),
      [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 0.0)],
    ),
    content="true",
  )
  debug_inspect(
    pts_close(
      cp.get_spaced_points(4),
      [
        (0.0, 0.0),
        (5.0, 0.0),
        (10.0, 0.0),
        (10.0, 5.0),
        (10.0, 10.0),
        (0.0, 0.0),
      ],
    ),
    content="true",
  )
  // closePath:首末不重合时补 LineCurve(末点→首点)
  let cp2 = @extras.CurvePath::new()
  cp2.add(
    @extras.Curve2Ref::Line(
      @extras.LineCurve::new(
        @math3d.Vector2::new(0.0, 0.0),
        @math3d.Vector2::new(10.0, 0.0),
      ),
    ),
  )
  cp2.add(
    @extras.Curve2Ref::Line(
      @extras.LineCurve::new(
        @math3d.Vector2::new(10.0, 0.0),
        @math3d.Vector2::new(10.0, 10.0),
      ),
    ),
  )
  cp2.close_path()
  debug_inspect(cp2.curves.length(), content="3")
  debug_inspect(
    pts_close(
      cp2.get_points(12),
      [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 0.0)],
    ),
    content="true",
  )
}

test "Path:moveTo/lineTo/quadraticCurveTo 组合 get_points(r186 实跑对拍)" {
  let p = @extras.Path::new()
  p.move_to(0.0, 0.0)
  p.line_to(3.0, 0.0)
  p.quadratic_curve_to(3.0, 3.0, 0.0, 3.0)
  p.line_to(0.0, 0.0)
  debug_inspect(v2close(p.current_point, 0.0, 0.0), content="true")
  let pts = p.get_points(12)
  debug_inspect(pts.length(), content="15")
  debug_inspect(
    pts_close(
      pts,
      [
        (0.0, 0.0),
        (3.0, 0.0),
        (2.979166666666666, 0.4791666666666666),
        (2.916666666666667, 0.9166666666666667),
        (2.8125, 1.3125),
        (2.6666666666666667, 1.6666666666666667),
        (2.479166666666666, 1.9791666666666665),
        (2.25, 2.25),
        (1.9791666666666665, 2.4791666666666667),
        (1.666666666666667, 2.6666666666666667),
        (1.3125, 2.8125),
        (0.9166666666666665, 2.9166666666666667),
        (0.4791666666666669, 2.9791666666666665),
        (0.0, 3.0),
        (0.0, 0.0),
      ],
    ),
    content="true",
  )
  // 纯折线:直线段分辨率 1,只出端点
  let p2 = @extras.Path::new()
  p2.move_to(0.0, 0.0)
  p2.line_to(10.0, 0.0)
  p2.line_to(10.0, 10.0)
  debug_inspect(
    pts_close(p2.get_points(12), [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0)]),
    content="true",
  )
}

test "Path:absarc/arc 采样点数与端点(ellipse 分辨率 divisions×2)" {
  let p = @extras.Path::new()
  p.absarc(a_x=0.0, a_y=0.0, a_radius=5.0, a_start_angle=0.0, a_end_angle=1.5707963267948966, a_clockwise=false)
  let pts = p.get_points(12)
  // 椭圆分支:分辨率 12×2=24 → 25 点
  debug_inspect(pts.length(), content="25")
  debug_inspect(v2close(pts[0], 5.0, 0.0), content="true")
  debug_inspect(
    v2close(pts[1], 4.989294616193018, 0.3270156461507153),
    content="true",
  )
  debug_inspect(
    v2close(pts[2], 4.957224306869052, 0.6526309611002579),
    content="true",
  )
  debug_inspect(
    v2close(pts[23], 0.3270156461507152, 4.989294616193018),
    content="true",
  )
  debug_inspect(
    v2close(pts[24], 3.061616997868383e-16, 5.0),
    content="true",
  )
  // arc:中心相对 currentPoint 偏移;curves 为空(moveTo 不建曲线)→
  // 椭圆起点不与 currentPoint 接合,仅椭圆 25 点
  let p2 = @extras.Path::new()
  p2.move_to(2.0, 3.0)
  p2.arc(a_x=-2.0, a_y=-3.0, a_radius=1.0, a_start_angle=0.0, a_end_angle=3.141592653589793, a_clockwise=false)
  let pts2 = p2.get_points(12)
  debug_inspect(pts2.length(), content="25")
  debug_inspect(v2close(pts2[0], 1.0, 0.0), content="true")
  debug_inspect(v2close(pts2[24], -1.0, 1.2246467991473532e-16), content="true")
  // 已有曲线时 absellipse 的接合线段(r186 "attempt to join"):
  // lineTo(2,3) 后 arc,椭圆起点 (1,0)≠currentPoint → 补 LineCurve
  let p3 = @extras.Path::new()
  p3.move_to(0.0, 0.0)
  p3.line_to(2.0, 3.0)
  p3.arc(a_x=-2.0, a_y=-3.0, a_radius=1.0, a_start_angle=0.0, a_end_angle=3.141592653589793, a_clockwise=false)
  debug_inspect(p3.curves().length(), content="3")
  let pts3 = p3.get_points(12)
  debug_inspect(pts3.length(), content="27")
  debug_inspect(v2close(pts3[1], 2.0, 3.0), content="true")
  debug_inspect(v2close(pts3[2], 1.0, 0.0), content="true")
  debug_inspect(
    v2close(pts3[26], -1.0, 1.2246467991473532e-16),
    content="true",
  )
}

test "Shape:moveTo 后 absarc 接合与 extract_points(r186 实跑对拍)" {
  let s = @extras.Shape::new()
  s.move_to(5.0, 1.0)
  s.absarc(a_x=1.0, a_y=1.0, a_radius=4.0, a_start_angle=0.0, a_end_angle=6.283185307179586, a_clockwise=false)
  // 椭圆起点 (5,1) 与 currentPoint 重合 → 不加接合线段
  let pts = s.get_points(12)
  debug_inspect(pts.length(), content="25")
  debug_inspect(v2close(pts[0], 5.0, 1.0), content="true")
  debug_inspect(
    v2close(pts[1], 4.863703305156273, 2.035276180410083),
    content="true",
  )
  debug_inspect(
    v2close(pts[2], 4.464101615137755, 3.0),
    content="true",
  )
  debug_inspect(
    v2close(pts[3], 3.8284271247461903, 3.82842712474619),
    content="true",
  )
  // extract_points:{shape, holes}
  let ex = s.extract_points(12)
  debug_inspect(ex.shape.length(), content="25")
  debug_inspect(ex.holes.length(), content="0")
}

test "ShapePath:单区域 CCW/CW(r186 toShapes 实跑对拍)" {
  // CCW 方形:1 shape 0 holes,曲线原序转移
  let sp1 = @extras.ShapePath::new()
  square_sub_path(sp1, 0.0, 0.0, 5.0, 1)
  let shapes1 = sp1.to_shapes()
  debug_inspect(shapes1.length(), content="1")
  debug_inspect(shapes1[0].holes.length(), content="0")
  debug_inspect(shapes1[0].curves().length(), content="4")
  // CW 方形:同为 1 shape 0 holes(winding 依带号面积自推导)
  let sp2 = @extras.ShapePath::new()
  square_sub_path(sp2, 0.0, 0.0, 5.0, -1)
  let shapes2 = sp2.to_shapes()
  debug_inspect(shapes2.length(), content="1")
  debug_inspect(shapes2[0].holes.length(), content="0")
  debug_inspect(
    pts_close(
      shapes2[0].get_points(12),
      [(-5.0, 5.0), (5.0, 5.0), (5.0, -5.0), (-5.0, -5.0), (-5.0, 5.0)],
    ),
    content="true",
  )
}

test "ShapePath:带孔区域分离两向绕向(r186 toShapes 实跑对拍)" {
  // 外 CCW + 孔 CW:孔归入 shape.holes
  let sp = @extras.ShapePath::new()
  square_sub_path(sp, 0.0, 0.0, 5.0, 1)
  square_sub_path(sp, 0.0, 0.0, 2.0, -1)
  let shapes = sp.to_shapes()
  debug_inspect(shapes.length(), content="1")
  debug_inspect(shapes[0].holes.length(), content="1")
  debug_inspect(
    pts_close(
      shapes[0].holes[0].get_points(12),
      [(-2.0, 2.0), (2.0, 2.0), (2.0, -2.0), (-2.0, -2.0), (-2.0, 2.0)],
    ),
    content="true",
  )
  // 外 CCW + 孔 CCW(同绕向):绕数不翻转 → 冗余排除,不构成孔
  let sp2 = @extras.ShapePath::new()
  square_sub_path(sp2, 0.0, 0.0, 5.0, 1)
  square_sub_path(sp2, 0.0, 0.0, 2.0, 1)
  let shapes2 = sp2.to_shapes()
  debug_inspect(shapes2.length(), content="1")
  debug_inspect(shapes2[0].holes.length(), content="0")
  // 外 CW + 孔 CW(同绕向):同上排除
  let sp3 = @extras.ShapePath::new()
  square_sub_path(sp3, 0.0, 0.0, 5.0, -1)
  square_sub_path(sp3, 0.0, 0.0, 2.0, -1)
  let shapes3 = sp3.to_shapes()
  debug_inspect(shapes3[0].holes.length(), content="0")
  // 外 CW + 孔 CCW:孔归入
  let sp4 = @extras.ShapePath::new()
  square_sub_path(sp4, 0.0, 0.0, 5.0, -1)
  square_sub_path(sp4, 0.0, 0.0, 2.0, 1)
  let shapes4 = sp4.to_shapes()
  debug_inspect(shapes4[0].holes.length(), content="1")
  debug_inspect(
    pts_close(
      shapes4[0].holes[0].get_points(12),
      [(-2.0, -2.0), (2.0, -2.0), (2.0, 2.0), (-2.0, 2.0), (-2.0, -2.0)],
    ),
    content="true",
  )
}

test "ShapePath:孔中岛与同绕向排除(r186 toShapes 实跑对拍)" {
  // 外 CCW(±5)+ 中环 CW(±4)+ 岛 CCW(±1):岛为容器 hole → 新顶层 outer
  let sp = @extras.ShapePath::new()
  square_sub_path(sp, 0.0, 0.0, 5.0, 1)
  square_sub_path(sp, 0.0, 0.0, 4.0, -1)
  square_sub_path(sp, 0.0, 0.0, 1.0, 1)
  let shapes = sp.to_shapes()
  debug_inspect(shapes.length(), content="2")
  debug_inspect(shapes[0].holes.length(), content="1")
  debug_inspect(shapes[0].curves().length(), content="4")
  debug_inspect(shapes[1].holes.length(), content="0")
  debug_inspect(shapes[1].curves().length(), content="4")
  debug_inspect(
    pts_close(
      shapes[1].get_points(12),
      [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0), (-1.0, -1.0)],
    ),
    content="true",
  )
  // 孔点序随子路径构造序(wind<0 自 pts[3] 起逆序)
  debug_inspect(
    pts_close(
      shapes[0].holes[0].get_points(12),
      [(-4.0, 4.0), (4.0, 4.0), (4.0, -4.0), (-4.0, -4.0), (-4.0, 4.0)],
    ),
    content="true",
  )
  // 全同绕向嵌套(外 CCW + 中 CCW + 岛 CCW):中环/岛均冗余排除
  let sp2 = @extras.ShapePath::new()
  square_sub_path(sp2, 0.0, 0.0, 5.0, 1)
  square_sub_path(sp2, 0.0, 0.0, 4.0, 1)
  square_sub_path(sp2, 0.0, 0.0, 1.0, 1)
  let shapes2 = sp2.to_shapes()
  debug_inspect(shapes2.length(), content="1")
  debug_inspect(shapes2[0].holes.length(), content="0")
}

test "ShapePath:splineThru 孔(分辨率 divisions×点数,r186 实跑对拍)" {
  // 外 CCW 方形 + CW 样条孔(过 5 点,分辨率 12×5=60 → 61 点)
  let sp = @extras.ShapePath::new()
  sp.move_to(-5.0, -5.0)
  sp.line_to(5.0, -5.0)
  sp.line_to(5.0, 5.0)
  sp.line_to(-5.0, 5.0)
  sp.line_to(-5.0, -5.0)
  sp.move_to(1.0, 1.0)
  sp.spline_thru([
    @math3d.Vector2::new(0.2, 2.5),
    @math3d.Vector2::new(1.0, 4.0),
    @math3d.Vector2::new(2.0, 3.0),
    @math3d.Vector2::new(1.0, 1.0),
  ])
  let shapes = sp.to_shapes()
  debug_inspect(shapes.length(), content="1")
  debug_inspect(shapes[0].holes.length(), content="1")
  let hp = shapes[0].holes[0].get_points(12)
  debug_inspect(hp.length(), content="61")
  debug_inspect(v2close(hp[0], 1.0, 1.0), content="true")
  debug_inspect(
    v2close(hp[1], 0.9665777777777778, 1.0564444444444445),
    content="true",
  )
  debug_inspect(
    v2close(hp[2], 0.9210666666666667, 1.1248888888888888),
    content="true",
  )
  debug_inspect(v2close(hp[60], 1.0, 1.0), content="true")
}
