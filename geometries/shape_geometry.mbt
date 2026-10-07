// three.js r186 src/geometries/ShapeGeometry.js(233 行)直译:单 shape(+
// holes)的 2D 平面几何,内部走 extras::shape_utils.triangulate_shape
// (earcut 耳切三角剖分),输出 position/uv/normal/index 四通道。
// 法线恒 +Z(r186 逐字:normals.push( 0, 0, 1 )),uv = 顶点 xy 原值
// (r186 注释 "world uvs")。
//
// 【与 r186 的入口差异记档】r186 入口形参 shapes 接受 Shape 或
// Array<Shape>(数组形态为每个 shape addGroup 分材质组);本仓 BufferGeometry
// 无 groups/multi-material 面,故只提供单 shape 入口(curve_segments 默认
// 12,MoonBit 无默认参数由调用方显式传入)。
// 【原地副作用记档】r186 addShape 对外轮廓/孔洞数组做原地 reverse,且
// triangulateShape 内部 removeDupEndPts 原地 pop 首尾重复点;两者都发生在
// 顶点输出之前,故顶点输出用的是"已归一绕向 + 已去首尾重点"的点列 ——
// 本仓数组同为引用语义,按同一顺序调用即复现该行为(shape_utils.mbt
// 记档同)。

///| ShapeGeometry:单 shape(+holes)三角剖分平面几何(r186
///| ShapeGeometry(shapes, curveSegments=12);单 shape 入口,见文件头
///| 入口差异记档)
pub fn shape_geometry(
  shape : @extras.Shape,
  curve_segments : Int,
) -> @core.BufferGeometry {
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []
  // allow single and array values for "shapes" parameter(r186):单 shape
  // 情形等价 addShape( shapes )
  let index_offset = positions.length() / 3

  let points = shape.extract_points(curve_segments)
  let shape_vertices = points.shape
  let shape_holes = points.holes

  // check direction of vertices(r186):外轮廓顺时针,孔洞逆时针;
  // JS Array.prototype.reverse 原地逆序,这里同副作用
  if !@extras.is_clock_wise(shape_vertices) {
    reverse_in_place(shape_vertices)
  }
  for h in 0..<shape_holes.length() {
    if @extras.is_clock_wise(shape_holes[h]) {
      reverse_in_place(shape_holes[h])
    }
  }

  let faces = @extras.triangulate_shape(shape_vertices, shape_holes)

  // join vertices of inner and outer paths to a single array(r186:
  // shapeVertices = shapeVertices.concat( shapeHole );注意 triangulate
  // 已原地去过首尾重点,这里读的是去重后的点列)
  let all_vertices : Array[@math3d.Vector2] = []
  for vertex in shape_vertices {
    all_vertices.push(vertex)
  }
  for h in 0..<shape_holes.length() {
    for vertex in shape_holes[h] {
      all_vertices.push(vertex)
    }
  }

  // vertices, normals, uvs(法线恒 +Z;uv 取顶点 xy 原值)
  for vertex in all_vertices {
    positions.push(vertex.x)
    positions.push(vertex.y)
    positions.push(0.0)
    normals.push(0.0)
    normals.push(0.0)
    normals.push(1.0)
    uvs.push(vertex.x)
    uvs.push(vertex.y)
  }

  // indices(face 索引 + 本 shape 的顶点偏移)
  for face in faces {
    indices.push(Int::reinterpret_as_uint(face[0] + index_offset))
    indices.push(Int::reinterpret_as_uint(face[1] + index_offset))
    indices.push(Int::reinterpret_as_uint(face[2] + index_offset))
  }

  @core.BufferGeometry::make(positions=positions, normals=normals, uvs=uvs, indices=indices)
}

///| 原地逆序(r186 Array.prototype.reverse 的副作用语义:数组长度不变,
///| 元素交换;调用方持有的同一引用可见逆序结果)
fn reverse_in_place(values : Array[@math3d.Vector2]) -> Unit {
  let n = values.length()
  let mut i = 0
  let mut j = n - 1
  while i < j {
    let tmp = values[i]
    values[i] = values[j]
    values[j] = tmp
    i += 1
    j -= 1
  }
}
