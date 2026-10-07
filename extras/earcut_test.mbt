// extras 包耳切三角剖分测试:基准 = threejs-ref build/three.cjs
// (r187dev,内容与 r186 稳定版一致)THREE.ShapeUtils.triangulateShape
// 同输入实跑输出的索引序列逐项对拍 + 多边形/三角形面积和互证 + 退化
// 路径手算,非自洽断言。

///| 浮点近似相等(1e-9)
fn tclose(a : Double, b : Double) -> Bool {
  (a - b).abs() < 1.0e-9
}

///| 展平索引序列与期望逐项相等
fn idx_eq(actual : Array[Array[Int]], expect : Array[Int]) -> Bool {
  let flat : Array[Int] = []
  for f in actual {
    flat.push(f[0])
    flat.push(f[1])
    flat.push(f[2])
  }
  if flat.length() != expect.length() {
    return false
  }
  for i in 0..<expect.length() {
    if flat[i] != expect[i] {
      return false
    }
  }
  true
}

///| 由扁平坐标数组取第 i 点
fn pt2(data : Array[Double], i : Int) -> @math3d.Vector2 {
  @math3d.Vector2::new(data[i * 2], data[i * 2 + 1])
}

test "earcut:无孔方形(2 三角)索引序列与 three.cjs 实跑逐项一致" {
  let contour = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(0.0, 1.0),
  ]
  let faces = @extras.triangulate_shape(contour, [])
  debug_inspect(idx_eq(faces, [2, 3, 0, 0, 1, 2]), content="true")
  // 三角形面积和 = 多边形面积(1)
  let data : Array[Double] = [
    0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0,
  ]
  let tris = @extras.earcut_triangulate(data, None, 2)
  let mut area_sum = 0.0
  let mut i = 0
  while i < tris.length() {
    let a = pt2(data, tris[i])
    let b = pt2(data, tris[i + 1])
    let c = pt2(data, tris[i + 2])
    area_sum += ((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)).abs() /
      2.0
    i += 3
  }
  debug_inspect(tclose(area_sum, 1.0), content="true")
  // deviation(面积相对偏差)≈ 0
  debug_inspect(@extras.earcut_deviation(data, None, 2, tris) < 1.0e-12, content="true")
}

test "earcut:方形+方孔(桥接消孔)索引与面积和" {
  let contour = [
    @math3d.Vector2::new(-1.0, -1.0),
    @math3d.Vector2::new(1.0, -1.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(-1.0, 1.0),
  ]
  let holes : Array[Array[@math3d.Vector2]] = [
    [
      @math3d.Vector2::new(0.0, 0.0),
      @math3d.Vector2::new(0.5, 0.0),
      @math3d.Vector2::new(0.5, 0.5),
      @math3d.Vector2::new(0.0, 0.5),
    ],
  ]
  let faces = @extras.triangulate_shape(contour, holes)
  debug_inspect(
    idx_eq(faces, [
      0, 4, 7, 5, 4, 0, 3, 0, 7, 5, 0, 1, 2, 3, 7, 6, 5, 1, 2, 7, 6, 6, 1, 2,
    ]),
    content="true",
  )
  // 面积和 = 4 − 0.25 = 3.75
  let data : Array[Double] = [
    -1.0, -1.0, 1.0, -1.0, 1.0, 1.0, -1.0, 1.0, 0.0, 0.0, 0.5, 0.0, 0.5, 0.5,
    0.0, 0.5,
  ]
  let tris = @extras.earcut_triangulate(data, Some([4]), 2)
  let mut area_sum = 0.0
  let mut i = 0
  while i < tris.length() {
    let a = pt2(data, tris[i])
    let b = pt2(data, tris[i + 1])
    let c = pt2(data, tris[i + 2])
    area_sum += ((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)).abs() /
      2.0
    i += 3
  }
  debug_inspect(tclose(area_sum, 3.75), content="true")
  debug_inspect(
    @extras.earcut_deviation(data, Some([4]), 2, tris) < 1.0e-12,
    content="true",
  )
}

test "earcut:L 形凹多边形(反射点路径)索引逐项一致" {
  let contour = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(2.0, 0.0),
    @math3d.Vector2::new(2.0, 1.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(1.0, 2.0),
    @math3d.Vector2::new(0.0, 2.0),
  ]
  let faces = @extras.triangulate_shape(contour, [])
  debug_inspect(
    idx_eq(faces, [4, 5, 0, 0, 1, 2, 3, 4, 0, 0, 2, 3]),
    content="true",
  )
}

test "earcut:边上共线退化点(filterPoints 路径)索引逐项一致" {
  // (0.5,0) 与 (1,0) 共线:滤除后索引仍指向原顶点序
  let contour = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(0.5, 0.0),
    @math3d.Vector2::new(1.0, 0.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(0.0, 1.0),
  ]
  let faces = @extras.triangulate_shape(contour, [])
  debug_inspect(idx_eq(faces, [3, 4, 0, 1, 2, 3, 3, 0, 1]), content="true")
}

test "earcut:双孔桥接顺序(稳定排序路径)索引逐项一致" {
  let contour = [
    @math3d.Vector2::new(-2.0, -2.0),
    @math3d.Vector2::new(2.0, -2.0),
    @math3d.Vector2::new(2.0, 2.0),
    @math3d.Vector2::new(-2.0, 2.0),
  ]
  let holes : Array[Array[@math3d.Vector2]] = [
    [
      @math3d.Vector2::new(-1.0, 0.0),
      @math3d.Vector2::new(-0.5, 0.0),
      @math3d.Vector2::new(-0.5, 0.5),
      @math3d.Vector2::new(-1.0, 0.5),
    ],
    [
      @math3d.Vector2::new(0.5, 0.0),
      @math3d.Vector2::new(1.0, 0.0),
      @math3d.Vector2::new(1.0, 0.5),
      @math3d.Vector2::new(0.5, 0.5),
    ],
  ]
  let faces = @extras.triangulate_shape(contour, holes)
  debug_inspect(
    idx_eq(faces, [
      5, 8, 11, 9, 4, 0, 3, 0, 4, 6, 5, 11, 9, 0, 1, 3, 4, 7, 10, 9, 1, 2, 3,
      7, 10, 1, 2, 2, 7, 6, 11, 10, 2, 2, 6, 11,
    ]),
    content="true",
  )
}

test "earcut:顺时针外环输入索引逐项一致(three.js 不预调整绕向)" {
  let contour = [
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(0.0, 1.0),
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(1.0, 0.0),
  ]
  let faces = @extras.triangulate_shape(contour, [])
  debug_inspect(idx_eq(faces, [1, 0, 3, 3, 2, 1]), content="true")
}

///| 100 边圆形顶点(过 80×dim 阈值,走 z-order 哈希路径)
fn circle100() -> Array[@math3d.Vector2] {
  let pts : Array[@math3d.Vector2] = []
  for i in 0..<100 {
    let a = i.to_double() / 100.0 * 6.283185307179586
    pts.push(@math3d.Vector2::new(@math.cos(a) * 5.0 + 3.0, @math.sin(a) * 4.0 - 1.0))
  }
  pts
}

test "earcut:100 边圆(z-order 哈希 + indexCurve/sortLinked 路径)索引逐项一致" {
  let pts = circle100()
  let faces = @extras.triangulate_shape(pts, [])
  debug_inspect(
    idx_eq(faces, [
      98, 99, 0, 0, 1, 2, 2, 3, 4, 4, 5, 6, 6, 7, 8, 8, 9, 10, 10, 11, 12, 12,
      13, 14, 14, 15, 16, 16, 17, 18, 18, 19, 20, 20, 21, 22, 22, 23, 24, 24,
      25, 26, 26, 27, 28, 28, 29, 30, 30, 31, 32, 32, 33, 34, 34, 35, 36, 36,
      37, 38, 38, 39, 40, 40, 41, 42, 42, 43, 44, 44, 45, 46, 46, 47, 48, 48,
      49, 50, 50, 51, 52, 52, 53, 54, 54, 55, 56, 56, 57, 58, 58, 59, 60, 60,
      61, 62, 62, 63, 64, 64, 65, 66, 66, 67, 68, 68, 69, 70, 70, 71, 72, 72,
      73, 74, 74, 75, 76, 76, 77, 78, 78, 79, 80, 80, 81, 82, 82, 83, 84, 84,
      85, 86, 86, 87, 88, 88, 89, 90, 90, 91, 92, 92, 93, 94, 94, 95, 96, 96,
      97, 98, 98, 0, 2, 2, 4, 6, 6, 8, 10, 10, 12, 14, 14, 16, 18, 18, 20, 22,
      22, 24, 26, 26, 28, 30, 30, 32, 34, 34, 36, 38, 38, 40, 42, 42, 44, 46,
      46, 48, 50, 50, 52, 54, 54, 56, 58, 58, 60, 62, 62, 64, 66, 66, 68, 70,
      70, 72, 74, 74, 76, 78, 78, 80, 82, 82, 84, 86, 86, 88, 90, 90, 92, 94,
      94, 96, 98, 98, 2, 6, 6, 10, 14, 14, 18, 22, 22, 26, 30, 30, 34, 38, 38,
      42, 46, 46, 50, 54, 54, 58, 62, 62, 66, 70, 70, 74, 78, 78, 82, 86, 86,
      90, 94, 94, 98, 6, 6, 14, 22, 22, 30, 38, 38, 46, 54, 54, 62, 70, 70,
      78, 86, 86, 94, 6, 6, 22, 38, 38, 54, 70, 70, 86, 6, 6, 38, 70,
    ]),
    content="true",
  )
  // 面积和 = 多边形面积(three.cjs 实跑 62.79051952931338)
  debug_inspect(tclose(@extras.area(pts), 62.79051952931338), content="true")
}

test "earcut:100 边圆 + 五边孔(哈希路径消孔)索引逐项一致" {
  let pts = circle100()
  let hole : Array[@math3d.Vector2] = []
  for i in 0..<5 {
    let a = i.to_double() / 5.0 * 6.283185307179586 + 0.3
    hole.push(@math3d.Vector2::new(@math.cos(a) * 1.5 + 3.0, @math.sin(a) * 1.2 - 1.0))
  }
  let faces = @extras.triangulate_shape(pts, [hole])
  debug_inspect(
    idx_eq(faces, [
      49, 102, 101, 103, 102, 49, 49, 50, 51, 51, 52, 53, 53, 54, 55, 55, 56,
      57, 57, 58, 59, 59, 60, 61, 61, 62, 63, 63, 64, 65, 65, 66, 67, 67, 68,
      69, 69, 70, 71, 71, 72, 73, 73, 74, 75, 75, 76, 77, 77, 78, 79, 79, 80,
      81, 81, 82, 83, 83, 84, 85, 85, 86, 87, 87, 88, 89, 89, 90, 91, 91, 92,
      93, 93, 94, 95, 95, 96, 97, 97, 98, 99, 99, 0, 1, 1, 2, 3, 3, 4, 5, 5,
      6, 7, 7, 8, 9, 9, 10, 11, 11, 12, 13, 13, 14, 15, 15, 16, 17, 17, 18,
      19, 19, 20, 21, 21, 22, 23, 23, 24, 25, 25, 26, 27, 27, 28, 29, 29, 30,
      31, 31, 32, 33, 33, 34, 35, 35, 36, 37, 37, 38, 39, 39, 40, 41, 41, 42,
      43, 43, 44, 45, 45, 46, 47, 47, 48, 49, 103, 49, 51, 51, 53, 55, 55, 57,
      59, 59, 61, 63, 63, 65, 67, 67, 69, 71, 71, 73, 75, 75, 77, 79, 79, 81,
      83, 83, 85, 87, 87, 89, 91, 91, 93, 95, 95, 97, 99, 99, 1, 3, 3, 5, 7,
      7, 9, 11, 11, 13, 15, 15, 17, 19, 19, 21, 23, 23, 25, 27, 27, 29, 31,
      31, 33, 35, 35, 37, 39, 39, 41, 43, 43, 45, 47, 47, 49, 101, 103, 51,
      55, 55, 59, 63, 63, 67, 71, 71, 75, 79, 79, 83, 87, 87, 91, 95, 95, 99,
      3, 3, 7, 11, 11, 15, 19, 19, 23, 27, 27, 31, 35, 35, 39, 43, 43, 47,
      101, 104, 103, 55, 55, 63, 71, 71, 79, 87, 87, 95, 3, 3, 11, 19, 19,
      27, 35, 35, 43, 101, 104, 55, 71, 71, 87, 3, 3, 19, 35, 35, 101, 100,
      104, 71, 3, 3, 35, 100, 100, 104, 3,
    ]),
    content="true",
  )
}

test "earcut:退化输入(有效点不足 3 个)返回空" {
  // 单点(自环节点)
  debug_inspect(
    @extras.earcut_triangulate([0.0, 0.0], None, 2).length(),
    content="0",
  )
  // 两点
  debug_inspect(
    @extras.earcut_triangulate([0.0, 0.0, 1.0, 0.0], None, 2).length(),
    content="0",
  )
  // 空数据
  debug_inspect(@extras.earcut_triangulate([], None, 2).length(), content="0")
}

test "earcut:dim>2 坐标跨步(Earcut.triangulate 三参语义)" {
  // 与 three.js earcut 默认 dim=2 不同,显式 dim=3 时索引按顶点(而非坐标)计。
  // 真值基准:r186/r187dev src/extras/lib/earcut.js(即 three.cjs 打包的同
  // 一实现;Earcut 包装类未从 build 导出,直调 lib 实跑)对同输入出
  // [2,3,0,0,1,2];方形(步长 3 取前两维)与 dim=2 方形同序
  let data : Array[Double] = [
    0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 1.0, 0.0,
  ]
  let tris = @extras.earcut_triangulate(data, None, 3)
  debug_inspect(tris.length(), content="6")
  let mut same = tris.length() == 6
  let expect = [2, 3, 0, 0, 1, 2]
  if same {
    for i in 0..<6 {
      if tris[i] != expect[i] {
        same = false
      }
    }
  }
  debug_inspect(same, content="true")
}
