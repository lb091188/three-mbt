// three.js r186 src/extras/ShapeUtils.js(114 行)直译:轮廓面积/绕向判定/
// 形状三角剖分。triangulate_shape 内部走 earcut,含 removeDupEndPts
// 预处理与 r186 的返回序(faces 为 [i,i,i] 三元组数组);
// remove_dup_end_pts 与 three.js 同为原地修改调用方数组。

///| 计算 2D 轮廓多边形面积(带号:r186 ShapeUtils.area,正=逆时针)
pub fn area(contour : Array[@math3d.Vector2]) -> Double {
  let n = contour.length()
  let mut a = 0.0
  let mut p = n - 1
  let mut q = 0
  while q < n {
    a += contour[p].x * contour[q].y - contour[q].x * contour[p].y
    p = q
    q += 1
  }
  a * 0.5
}

///| 轮廓是否顺时针绕向(r186 ShapeUtils.isClockWise = area < 0)
pub fn is_clock_wise(pts : Array[@math3d.Vector2]) -> Bool {
  area(pts) < 0.0
}

///| 原地移除首尾重复点(r186 removeDupEndPts:长度>2 且末点等于首点时
///|  pop 末点)
pub fn remove_dup_end_pts(points : Array[@math3d.Vector2]) -> Unit {
  let l = points.length()
  if l > 2 && points[l - 1].equals(points[0]) {
    ignore(points.pop())
  }
}

///| 形状三角剖分(r186 ShapeUtils.triangulateShape):返回顶点索引三元组
///| 数组;contour/holes 会被原地 remove_dup_end_pts(three.js 同副作用)
pub fn triangulate_shape(
  contour : Array[@math3d.Vector2],
  holes : Array[Array[@math3d.Vector2]],
) -> Array[Array[Int]] {
  // 扁平顶点数组 [x0,y0,x1,y1,...] 与孔首点索引
  let vertices : Array[Double] = []
  let hole_indices : Array[Int] = []
  let faces : Array[Array[Int]] = []
  remove_dup_end_pts(contour)
  add_contour(vertices, contour)
  let mut hole_index = contour.length()
  for i in 0..<holes.length() {
    remove_dup_end_pts(holes[i])
  }
  for i in 0..<holes.length() {
    hole_indices.push(hole_index)
    hole_index += holes[i].length()
    add_contour(vertices, holes[i])
  }
  let triangles = earcut_triangulate(vertices, Some(hole_indices), 2)
  let mut i = 0
  while i < triangles.length() {
    faces.push([triangles[i], triangles[i + 1], triangles[i + 2]])
    i += 3
  }
  faces
}

///| 轮廓压入扁平顶点数组(r186 addContour)
fn add_contour(
  vertices : Array[Double],
  contour : Array[@math3d.Vector2],
) -> Unit {
  for i in 0..<contour.length() {
    vertices.push(contour[i].x)
    vertices.push(contour[i].y)
  }
}
