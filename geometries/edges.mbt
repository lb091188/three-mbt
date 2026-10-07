// three.js EdgesGeometry 迁移:对既有几何提取阈值边(相邻面夹角超过 threshold_angle
// 才输出;顶点坐标按 1e-4 精度哈希判定重合)。输出为纯位置非索引线段几何。

///| EdgesGeometry:阈值边。参数对应 three.js EdgesGeometry:
///| geometry(源几何,索引/非索引皆可)、threshold_angle(度,r186 默认 1,需调用方显式传);
///| 边按有向哈希配对:邻接面共享边(反向哈希相遇)时,两面法线点积
///| ≤ cos(threshold_angle·π/180) 则输出该边;无邻面的边界边直接输出;
///| 顶点重合判定 = 坐标×10⁴ 四舍五入取整后的串键(r186 模板字面量同式);
///| 哈希重合的退化三角形(重复顶点)跳过;索引越界的三角防御性跳过
///| (r186 此处会产出 NaN 哈希、永不配对,跳过等价且不污染边表)
pub fn edges(
  geometry : @core.BufferGeometry,
  threshold_angle : Double,
) -> @core.BufferGeometry {
  let precision_points = 4
  let precision = @math.pow(10.0, Double::from_int(precision_points))
  let threshold_dot = @math.cos(@math3d.MathUtils::deg_to_rad(threshold_angle))
  let positions : Array[Double] = []
  let indexed = geometry.indices.length() > 0
  let index_count = if indexed {
    geometry.indices.length()
  } else {
    geometry.positions.length() / 3
  }
  // 边表:键 = "顶点哈希0_顶点哈希1"(有向);值 None 表示已配对消费(r186 置 null 同式)
  let edge_data : @hashmap.HashMap[String, EdgesEntry?] = @hashmap.HashMap(
    [], capacity=64,
  )
  for i in 0..<(index_count / 3) {
    // 取三角三顶点的顶点索引(索引化走索引缓冲、非索引化即缓冲位)
    let vertex_indices : Array[Int] = if indexed {
      [
        geometry.indices[i * 3].reinterpret_as_int(),
        geometry.indices[i * 3 + 1].reinterpret_as_int(),
        geometry.indices[i * 3 + 2].reinterpret_as_int(),
      ]
    } else {
      [i * 3, i * 3 + 1, i * 3 + 2]
    }
    let vertex_count = geometry.positions.length() / 3
    let mut in_bounds = true
    for vi in vertex_indices {
      if vi < 0 || vi >= vertex_count {
        in_bounds = false
        break
      }
    }
    if !in_bounds {
      continue
    }
    let tri : Array[@math3d.Vector3] = [
      edges_vertex(geometry.positions, vertex_indices[0]),
      edges_vertex(geometry.positions, vertex_indices[1]),
      edges_vertex(geometry.positions, vertex_indices[2]),
    ]
    let normal = @math3d.Triangle::get_normal(tri[0], tri[1], tri[2])
    let hashes : Array[String] = [
      edges_vertex_hash(tri[0], precision),
      edges_vertex_hash(tri[1], precision),
      edges_vertex_hash(tri[2], precision),
    ]
    // 退化三角形(哈希重合的重复顶点)跳过
    if hashes[0] == hashes[1] ||
      hashes[1] == hashes[2] ||
      hashes[2] == hashes[0] {
      continue
    }
    // 逐有向边配对
    for j in 0..<3 {
      let j_next = (j + 1) % 3
      let hash = hashes[j] + "_" + hashes[j_next]
      let reverse_hash = hashes[j_next] + "_" + hashes[j]
      match edge_data.get(reverse_hash) {
        Some(Some(entry)) => {
          // 找到邻接面的反向边:满足阈值则输出,然后消费该表项
          if normal.dot(entry.normal) <= threshold_dot {
            positions.push(tri[j].x)
            positions.push(tri[j].y)
            positions.push(tri[j].z)
            positions.push(tri[j_next].x)
            positions.push(tri[j_next].y)
            positions.push(tri[j_next].z)
          }
          edge_data.set(reverse_hash, None)
        }
        _ => {
          // 无活反向边:同向键不存在时登记本边
          if !edge_data.contains(hash) {
            let entry : EdgesEntry = {
              index0: vertex_indices[j],
              index1: vertex_indices[j_next],
              normal,
            }
            edge_data.set(hash, Some(entry))
          }
        }
      }
    }
  }
  // 剩余未配对的边界边直接输出(HashMap 无序,输出顺序与 r186 插入序不同,
  // 边集合内容一致)
  edge_data.each(
    (_, entry) => {
      match entry {
        Some(e) => {
          let v0 = edges_vertex(geometry.positions, e.index0)
          let v1 = edges_vertex(geometry.positions, e.index1)
          positions.push(v0.x)
          positions.push(v0.y)
          positions.push(v0.z)
          positions.push(v1.x)
          positions.push(v1.y)
          positions.push(v1.z)
        }
        None => ()
      }
    },
  )
  { positions, normals: [], uvs: [], colors: [], indices: [] }
}

///| 边表表项:端点顶点索引(索引化/非索引化统一为顶点号)与所属面法线
priv struct EdgesEntry {
  index0 : Int
  index1 : Int
  normal : @math3d.Vector3
}

///| 按顶点号取顶点
fn edges_vertex(positions : Array[Double], i : Int) -> @math3d.Vector3 {
  @math3d.Vector3::new(
    positions[i * 3],
    positions[i * 3 + 1],
    positions[i * 3 + 2],
  )
}

///| 顶点坐标哈希:三分量 ×precision 四舍五入取整后拼串(r186 模板字面量同式)
fn edges_vertex_hash(v : @math3d.Vector3, precision : Double) -> String {
  let x = (v.x * precision).round().to_int()
  let y = (v.y * precision).round().to_int()
  let z = (v.z * precision).round().to_int()
  "\{x},\{y},\{z}"
}
