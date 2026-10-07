// three.js WireframeGeometry 迁移:把几何展开为独立边(全边、无阈值),
// 共享边按坐标串键去重。输出为纯位置非索引线段几何。

///| WireframeGeometry:线框展开。参数对应 three.js WireframeGeometry:
///| geometry(源几何,索引/非索引皆可;无 groups 概念,索引化时按单一全量组处理);
///| 每个三角的三条边 (v[j], v[(j+1)%3]) 依双向串键去重后成对输出端点;
///| 串键取原始 Double 串化(r186 模板字面量同式,-0.0 归一为 0 与 JS `${-0}` 出 "0" 同效);
///| 索引越界的边防御性跳过
pub fn wireframe(geometry : @core.BufferGeometry) -> @core.BufferGeometry {
  let positions : Array[Double] = []
  // 双向键集合(hash1/hash2 同时登记,任一命中即重复)
  let seen : @hashmap.HashMap[String, Bool] = @hashmap.HashMap([], capacity=64)
  let vertex_count = geometry.positions.length() / 3
  if geometry.indices.length() > 0 {
    // 索引化:逐索引三角逐边
    for i in 0..<(geometry.indices.length() / 3) {
      for j in 0..<3 {
        let index1 = geometry.indices[i * 3 + j].reinterpret_as_int()
        let index2 = geometry.indices[i * 3 + (j + 1) % 3].reinterpret_as_int()
        if index1 < 0 || index2 < 0 || index1 >= vertex_count || index2 >= vertex_count {
          continue
        }
        wireframe_push_unique(
          positions,
          seen,
          wireframe_vertex(geometry.positions, index1),
          wireframe_vertex(geometry.positions, index2),
        )
      }
    }
  } else {
    // 非索引化:逐缓冲三角逐边
    for i in 0..<(vertex_count / 3) {
      for j in 0..<3 {
        wireframe_push_unique(
          positions,
          seen,
          wireframe_vertex(geometry.positions, 3 * i + j),
          wireframe_vertex(geometry.positions, 3 * i + (j + 1) % 3),
        )
      }
    }
  }
  { positions, normals: [], uvs: [], colors: [], indices: [] }
}

///| isUniqueEdge + 输出:双向键查重,首次出现则成对压入端点
fn wireframe_push_unique(
  positions : Array[Double],
  seen : @hashmap.HashMap[String, Bool],
  start : @math3d.Vector3,
  end : @math3d.Vector3,
) -> Unit {
  let hash1 = wireframe_coord_key(start) + "-" + wireframe_coord_key(end)
  let hash2 = wireframe_coord_key(end) + "-" + wireframe_coord_key(start)
  if seen.contains(hash1) || seen.contains(hash2) {
    // 重合边(任一方向已见)不再输出
    ()
  } else {
    seen.set(hash1, true)
    seen.set(hash2, true)
    positions.push(start.x)
    positions.push(start.y)
    positions.push(start.z)
    positions.push(end.x)
    positions.push(end.y)
    positions.push(end.z)
  }
}

///| 顶点坐标键:三分量原始 Double 串化(-0.0 归一为 0.0,
///| 对齐 JS 模板字面量把 -0 串化成 "0" 的行为)
fn wireframe_coord_key(v : @math3d.Vector3) -> String {
  let x = if v.x == 0.0 { 0.0 } else { v.x }
  let y = if v.y == 0.0 { 0.0 } else { v.y }
  let z = if v.z == 0.0 { 0.0 } else { v.z }
  "\{x},\{y},\{z}"
}

///| 按顶点号取顶点
fn wireframe_vertex(positions : Array[Double], i : Int) -> @math3d.Vector3 {
  @math3d.Vector3::new(
    positions[i * 3],
    positions[i * 3 + 1],
    positions[i * 3 + 2],
  )
}
