// extras 包 ShapeUtils 测试:面积带号/绕向判定/首尾重复点消除与
// triangulate_shape 的 removeDupEndPts 预处理(输入带重复末点,与
// three.cjs 同输入实跑对拍)。

test "ShapeUtils:area 带号与 is_clock_wise 判定" {
  // CCW 单位方形 area = +1(r186 实跑 1.0000000000000000)
  let ccw = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(0.0, 1.0),
  ]
  debug_inspect(tclose(@extras.area(ccw), 1.0), content="true")
  debug_inspect(@extras.is_clock_wise(ccw), content="false")
  // CW 同方形 area = −1 → 顺时针
  let cw = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(0.0, 1.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(1.0, 0.0),
  ]
  debug_inspect(tclose(@extras.area(cw), -1.0), content="true")
  debug_inspect(@extras.is_clock_wise(cw), content="true")
  // 三角形 area = 1/2
  let tri = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(0.0, 1.0),
  ]
  debug_inspect(tclose(@extras.area(tri), 0.5), content="true")
}

test "ShapeUtils:remove_dup_end_pts 原地消除首尾同点" {
  let pts : Array[@math3d.Vector2] = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(0.0, 1.0),
    @math3d.Vector2::new(0.0, 0.0),
  ]
  @extras.remove_dup_end_pts(pts)
  debug_inspect(pts.length(), content="4")
  debug_inspect(pts[3].equals(@math3d.Vector2::new(0.0, 1.0)), content="true")
  // 长度 ≤ 2 不动;末点≠首点不动
  let two = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(0.0, 0.0),
  ]
  // 长度 3>2 且末=首 → pop
  @extras.remove_dup_end_pts(two)
  debug_inspect(two.length(), content="2")
  let clean = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(1.0, 1.0),
  ]
  @extras.remove_dup_end_pts(clean)
  debug_inspect(clean.length(), content="3")
}

test "ShapeUtils:triangulate_shape 输入带重复末点(预处理后与净输入同序)" {
  // three.cjs 对同输入(含重复末点)实跑 = [2,3,0,0,1,2](removeDupEndPts
  // 先行,与净方形逐项一致)
  let contour : Array[@math3d.Vector2] = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(0.0, 1.0),
    @math3d.Vector2::new(0.0, 0.0),
  ]
  let faces = @extras.triangulate_shape(contour, [])
  debug_inspect(idx_eq(faces, [2, 3, 0, 0, 1, 2]), content="true")
  // 输入被原地裁末(three.js 同副作用)
  debug_inspect(contour.length(), content="4")
}

test "ShapeUtils:triangulate_shape 返回三元组形态(faces 数组)" {
  let contour = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(0.0, 1.0),
  ]
  let faces = @extras.triangulate_shape(contour, [])
  debug_inspect(faces.length(), content="2")
  debug_inspect(faces[0].length(), content="3")
  debug_inspect(faces[1].length(), content="3")
}
