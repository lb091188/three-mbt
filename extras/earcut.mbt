// three.js r186 src/extras/lib/earcut.js(mapbox/earcut v3.0.2)全量直译:
// linked-list 耳切三角剖分。r186 的 src/extras/Earcut.js 只是 28 行薄包装
// (Earcut.triangulate 直接转调本实现),本包按此出口一个
// earcut_triangulate 函数,不单列 struct。
//
// 结点链用可空 prev/next(与 JS null 一致;入环后恒非空,解引用处 unwrap
// 不会踩空);对象同一性比较用 physical_equal 对应 JS 的 ===(结点含 mut
// 字段必为堆对象,physical_equal 即引用相等)。
//
// 孔队列排序:JS Array.prototype.sort 自 ES2019 起保证稳定,而
// moonbitlang/core 的 Array::sort_by 是不稳定快排,为保证
// compareXYSlope 全平局时与 r186 结果逐字一致,自实现稳定归并排序。
//
// 私有辅助名前缀 node_/sign_d 等:与 ShapeUtils.area 等公开 API 区分,
// 公式逐字对齐 r186 同名函数。

///| 耳切多边形结点(环形双向链表 + z-order 侧链)
priv struct EarcutNode {
  // 顶点在坐标数组中的索引(r186 node.i 语义;退化剔除后仍保留原索引)
  i : Int
  x : Double
  y : Double
  mut prev : EarcutNode?
  mut next : EarcutNode?
  // z-order 曲线值(0 表未算)
  mut z : Int
  mut prev_z : EarcutNode?
  mut next_z : EarcutNode?
  // 是否 steiner 点(退化为单点的孔)
  mut steiner : Bool
}

///| 建点(JS createNode:prev/next/prevZ/nextZ 置 null)
fn create_node(i : Int, x : Double, y : Double) -> EarcutNode {
  {
    i,
    x,
    y,
    prev: None,
    next: None,
    z: 0,
    prev_z: None,
    next_z: None,
    steiner: false,
  }
}

///| 建点并接在 last 之后(last 为空则自环)(JS insertNode)
fn insert_node(
  i : Int,
  x : Double,
  y : Double,
  last : EarcutNode?,
) -> EarcutNode {
  let p = create_node(i, x, y)
  match last {
    None => {
      p.prev = Some(p)
      p.next = Some(p)
    }
    Some(l) => {
      p.next = l.next
      p.prev = Some(l)
      l.next.unwrap().prev = Some(p)
      l.next = Some(p)
    }
  }
  p
}

///| 摘除结点并维护 z-order 侧链(JS removeNode)
fn remove_node(p : EarcutNode) -> Unit {
  p.next.unwrap().prev = p.prev
  p.prev.unwrap().next = p.next
  match p.prev_z {
    Some(pz) => pz.next_z = p.next_z
    None => ()
  }
  match p.next_z {
    Some(nz) => nz.prev_z = p.prev_z
    None => ()
  }
}

///| 三角形有向面积(JS area(p,q,r),命名加 node_ 前缀见文件头注记)
fn node_area(p : EarcutNode, q : EarcutNode, r : EarcutNode) -> Double {
  (q.y - p.y) * (r.x - q.x) - (q.x - p.x) * (r.y - q.y)
}

///| 两点坐标相等(JS equals)
fn node_equals(p1 : EarcutNode, p2 : EarcutNode) -> Bool {
  p1.x == p2.x && p1.y == p2.y
}

///| earcut 主入口:三角剖分,返回扁平三角形索引数组
///| (data 为 [x0,y0,x1,y1,...],hole_indices 为各孔首点索引,dim 为每顶
///|  点坐标数 —— r186 earcut(data, holeIndices, dim=2),包装类 Earcut
///|  不再单列)
pub fn earcut_triangulate(
  data : Array[Double],
  hole_indices : Array[Int]?,
  dim : Int,
) -> Array[Int] {
  let triangles : Array[Int] = []
  let has_holes = hole_indices is Some(his) && his.length() > 0
  let outer_len = if has_holes {
    (hole_indices.unwrap()[0]) * dim
  } else {
    data.length()
  }
  let mut outer_node = linked_list(data, 0, outer_len, dim, true)
  match outer_node {
    None => return triangles
    Some(on) => {
      if physical_equal(on.next.unwrap(), on.prev.unwrap()) {
        // 有效点不足 3 个
        return triangles
      }
    }
  }
  // 形状不平凡时后续用 z-order 曲线哈希,先算外环包围盒
  let mut min_x = 0.0
  let mut min_y = 0.0
  let mut inv_size = 0.0
  if has_holes {
    outer_node = eliminate_holes(data, hole_indices.unwrap(), outer_node, dim)
  }
  if data.length() > 80 * dim {
    min_x = data[0]
    min_y = data[1]
    let mut max_x = min_x
    let mut max_y = min_y
    let mut i = dim
    while i < outer_len {
      let x = data[i]
      let y = data[i + 1]
      if x < min_x {
        min_x = x
      }
      if y < min_y {
        min_y = y
      }
      if x > max_x {
        max_x = x
      }
      if y > max_y {
        max_y = y
      }
      i += dim
    }
    // min_x/min_y/inv_size 之后用于把坐标变换到 15 位整数域算 z-order
    inv_size = max_double(max_x - min_x, max_y - min_y)
    inv_size = if inv_size != 0.0 { 32767.0 / inv_size } else { 0.0 }
  }
  earcut_linked(outer_node, triangles, dim, min_x, min_y, inv_size, 0)
  triangles
}

///| 按指定绕向把点集建成环形双向链表(JS linkedList)
fn linked_list(
  data : Array[Double],
  start : Int,
  end : Int,
  dim : Int,
  clockwise : Bool,
) -> EarcutNode? {
  let mut last : EarcutNode? = None
  if clockwise == (signed_area(data, start, end, dim) > 0.0) {
    let mut i = start
    while i < end {
      last = Some(insert_node(i / dim, data[i], data[i + 1], last))
      i += dim
    }
  } else {
    let mut i = end - dim
    while i >= start {
      last = Some(insert_node(i / dim, data[i], data[i + 1], last))
      i -= dim
    }
  }
  match last {
    Some(l) => {
      if node_equals(l, l.next.unwrap()) {
        remove_node(l)
        last = l.next
      }
    }
    None => ()
  }
  last
}

///| 剔除共线或重复点(JS filterPoints;end 空时回退 start)
fn filter_points(
  start : EarcutNode?,
  end_in : EarcutNode?,
) -> EarcutNode? {
  match start {
    None => return start
    Some(_) => ()
  }
  let mut end = match end_in {
    Some(e) => e
    None => start.unwrap()
  }
  let mut p = start.unwrap()
  let mut again = true
  // JS do {...} while (again || p !== end)
  while again || !(physical_equal(p, end)) {
    again = false
    if !(p.steiner) &&
      (
        node_equals(p, p.next.unwrap()) ||
        node_area(p.prev.unwrap(), p, p.next.unwrap()) == 0.0
      ) {
      remove_node(p)
      p = p.prev.unwrap()
      end = p
      if physical_equal(p, p.next.unwrap()) {
        break
      }
      again = true
    } else {
      p = p.next.unwrap()
    }
  }
  Some(end)
}

///| 耳切主循环(JS earcutLinked;pass 0→1→2 逐级兜底)
fn earcut_linked(
  ear_in : EarcutNode?,
  triangles : Array[Int],
  dim : Int,
  min_x : Double,
  min_y : Double,
  inv_size : Double,
  pass : Int,
) -> Unit {
  let mut ear : EarcutNode = match ear_in {
    None => return
    Some(e) => e
  }
  // pass 0 时把多边形结点按 z-order 互链
  if pass == 0 && inv_size != 0.0 {
    index_curve(ear, min_x, min_y, inv_size)
  }
  let mut stop = ear
  // 逐个切耳
  while !(physical_equal(ear.prev.unwrap(), ear.next.unwrap())) {
    let prev = ear.prev.unwrap()
    let next = ear.next.unwrap()
    let cut = if inv_size != 0.0 {
      is_ear_hashed(ear, min_x, min_y, inv_size)
    } else {
      is_ear(ear)
    }
    if cut {
      triangles.push(prev.i)
      triangles.push(ear.i)
      triangles.push(next.i)
      remove_node(ear)
      // 跳过下一顶点可减少细长三角形
      ear = next.next.unwrap()
      stop = next.next.unwrap()
      continue
    }
    ear = next
    // 整圈走完仍找不到耳
    if physical_equal(ear, stop) {
      if pass == 0 {
        // 先试剔除退化点再切一轮
        earcut_linked(
          filter_points(Some(ear), None),
          triangles,
          dim,
          min_x,
          min_y,
          inv_size,
          1,
        )
      } else if pass == 1 {
        // 再试局部修复小自交
        let cured = cure_local_intersections(
          filter_points(Some(ear), None).unwrap(),
          triangles,
        )
        earcut_linked(
          Some(cured),
          triangles,
          dim,
          min_x,
          min_y,
          inv_size,
          2,
        )
      } else if pass == 2 {
        // 最后手段:沿合法对角线分裂剩余多边形
        split_earcut(
          filter_points(Some(ear), None).unwrap(),
          triangles,
          dim,
          min_x,
          min_y,
          inv_size,
        )
      }
      break
    }
  }
}

///| 结点与其相邻结点是否构成合法耳(JS isEar)
fn is_ear(ear : EarcutNode) -> Bool {
  let a = ear.prev.unwrap()
  let b = ear
  let c = ear.next.unwrap()
  if node_area(a, b, c) >= 0.0 {
    return false
  }
  // 反射点,不能成耳
  let ax = a.x
  let bx = b.x
  let cx = c.x
  let ay = a.y
  let by = b.y
  let cy = c.y
  // 三角形包围盒
  let x0 = min_double(ax, min_double(bx, cx))
  let y0 = min_double(ay, min_double(by, cy))
  let x1 = max_double(ax, max_double(bx, cx))
  let y1 = max_double(ay, max_double(by, cy))
  let mut p = c.next.unwrap()
  while !(physical_equal(p, a)) {
    if p.x >= x0 &&
      p.x <= x1 &&
      p.y >= y0 &&
      p.y <= y1 &&
      point_in_triangle_except_first(ax, ay, bx, by, cx, cy, p.x, p.y) &&
      node_area(p.prev.unwrap(), p, p.next.unwrap()) >= 0.0 {
      return false
    }
    p = p.next.unwrap()
  }
  true
}

///| z-order 哈希加速的成耳判定(JS isEarHashed)
fn is_ear_hashed(
  ear : EarcutNode,
  min_x : Double,
  min_y : Double,
  inv_size : Double,
) -> Bool {
  let a = ear.prev.unwrap()
  let b = ear
  let c = ear.next.unwrap()
  if node_area(a, b, c) >= 0.0 {
    return false
  }
  // 反射点,不能成耳
  let ax = a.x
  let bx = b.x
  let cx = c.x
  let ay = a.y
  let by = b.y
  let cy = c.y
  // 三角形包围盒
  let x0 = min_double(ax, min_double(bx, cx))
  let y0 = min_double(ay, min_double(by, cy))
  let x1 = max_double(ax, max_double(bx, cx))
  let y1 = max_double(ay, max_double(by, cy))
  // 当前三角形包围盒的 z-order 范围
  let min_z = z_order(x0, y0, min_x, min_y, inv_size)
  let max_z = z_order(x1, y1, min_x, min_y, inv_size)
  let mut p = ear.prev_z
  let mut n = ear.next_z
  // 沿 z-order 双向查找三角形内部的点
  while p is Some(pv) && pv.z >= min_z && n is Some(nv) && nv.z <= max_z {
    if pv.x >= x0 &&
      pv.x <= x1 &&
      pv.y >= y0 &&
      pv.y <= y1 &&
      !(physical_equal(pv, a)) &&
      !(physical_equal(pv, c)) &&
      point_in_triangle_except_first(ax, ay, bx, by, cx, cy, pv.x, pv.y) &&
      node_area(pv.prev.unwrap(), pv, pv.next.unwrap()) >= 0.0 {
      return false
    }
    p = pv.prev_z
    if nv.x >= x0 &&
      nv.x <= x1 &&
      nv.y >= y0 &&
      nv.y <= y1 &&
      !(physical_equal(nv, a)) &&
      !(physical_equal(nv, c)) &&
      point_in_triangle_except_first(ax, ay, bx, by, cx, cy, nv.x, nv.y) &&
      node_area(nv.prev.unwrap(), nv, nv.next.unwrap()) >= 0.0 {
      return false
    }
    n = nv.next_z
  }
  // 沿 z-order 降序继续找
  while p is Some(pv) && pv.z >= min_z {
    if pv.x >= x0 &&
      pv.x <= x1 &&
      pv.y >= y0 &&
      pv.y <= y1 &&
      !(physical_equal(pv, a)) &&
      !(physical_equal(pv, c)) &&
      point_in_triangle_except_first(ax, ay, bx, by, cx, cy, pv.x, pv.y) &&
      node_area(pv.prev.unwrap(), pv, pv.next.unwrap()) >= 0.0 {
      return false
    }
    p = pv.prev_z
  }
  // 沿 z-order 升序继续找
  while n is Some(nv) && nv.z <= max_z {
    if nv.x >= x0 &&
      nv.x <= x1 &&
      nv.y >= y0 &&
      nv.y <= y1 &&
      !(physical_equal(nv, a)) &&
      !(physical_equal(nv, c)) &&
      point_in_triangle_except_first(ax, ay, bx, by, cx, cy, nv.x, nv.y) &&
      node_area(nv.prev.unwrap(), nv, nv.next.unwrap()) >= 0.0 {
      return false
    }
    n = nv.next_z
  }
  true
}

///| 局部修复小自交(JS cureLocalIntersections)
fn cure_local_intersections(
  start : EarcutNode,
  triangles : Array[Int],
) -> EarcutNode {
  let mut p = start
  let mut s = start
  // JS do {...} while (p !== start)(start 随修复推进更新)
  while true {
    let a = p.prev.unwrap()
    let b = p.next.unwrap().next.unwrap()
    if !(node_equals(a, b)) &&
      intersects(a, p, p.next.unwrap(), b) &&
      locally_inside(a, b) &&
      locally_inside(b, a) {
      triangles.push(a.i)
      triangles.push(p.i)
      triangles.push(b.i)
      // 摘除涉及的两个结点
      remove_node(p)
      remove_node(p.next.unwrap())
      p = b
      s = b
    }
    p = p.next.unwrap()
    if physical_equal(p, s) {
      break
    }
  }
  filter_points(Some(p), None).unwrap()
}

///| 沿合法对角线把多边形分成两半分别耳切(JS splitEarcut)
fn split_earcut(
  start : EarcutNode,
  triangles : Array[Int],
  dim : Int,
  min_x : Double,
  min_y : Double,
  inv_size : Double,
) -> Unit {
  // 找一条能把多边形一分为二的合法对角线
  let mut a = start
  let mut done = false
  while true {
    if done {
      break
    }
    let mut b = a.next.unwrap().next.unwrap()
    while !(physical_equal(b, a.prev.unwrap())) {
      if a.i != b.i && is_valid_diagonal(a, b) {
        // 按对角线把多边形分裂成两半
        let mut c = split_polygon(a, b)
        // 修掉切点附近的共线点(filterPoints 返回尾结点,可能换头)
        let fa = filter_points(Some(a), a.next).unwrap()
        c = filter_points(Some(c), c.next).unwrap()
        // 两半分别耳切
        earcut_linked(Some(fa), triangles, dim, min_x, min_y, inv_size, 0)
        earcut_linked(Some(c), triangles, dim, min_x, min_y, inv_size, 0)
        done = true
        break
      }
      b = b.next.unwrap()
    }
    if done {
      break
    }
    a = a.next.unwrap()
    if physical_equal(a, start) {
      break
    }
  }
}

///| 把所有孔桥接进外环,得到无孔单环(JS eliminateHoles)
fn eliminate_holes(
  data : Array[Double],
  hole_indices : Array[Int],
  outer_node_in : EarcutNode?,
  dim : Int,
) -> EarcutNode? {
  let queue : Array[EarcutNode] = []
  let len = hole_indices.length()
  for i in 0..<len {
    let start = hole_indices[i] * dim
    let end = if i < len - 1 {
      hole_indices[i + 1] * dim
    } else {
      data.length()
    }
    let list = linked_list(data, start, end, dim, false).unwrap()
    if physical_equal(list, list.next.unwrap()) {
      list.steiner = true
    }
    queue.push(get_leftmost(list))
  }
  stable_sort_by_node(queue, compare_xy_slope)
  // 从左到右处理孔
  let mut outer_node = outer_node_in
  for i in 0..<queue.length() {
    outer_node = eliminate_hole(queue[i], outer_node)
  }
  outer_node
}

///| 孔队列排序比较器(JS compareXYSlope:x 平局比 y,再平局比出口斜率)
fn compare_xy_slope(a : EarcutNode, b : EarcutNode) -> Int {
  let mut result = a.x - b.x
  // 两个孔的最左点重合于同一顶点时按逆时针排序,保证找到的桥接点必是
  // 它们的重合点
  if result == 0.0 {
    result = a.y - b.y
    if result == 0.0 {
      let a_slope = (a.next.unwrap().y - a.y) / (a.next.unwrap().x - a.x)
      let b_slope = (b.next.unwrap().y - b.y) / (b.next.unwrap().x - b.x)
      result = a_slope - b_slope
    }
  }
  sign_d(result)
}

///| 稳定归并排序(等价 JS 稳定 Array.prototype.sort;见文件头注记)
fn stable_sort_by_node(
  arr : Array[EarcutNode],
  cmp : (EarcutNode, EarcutNode) -> Int,
) -> Unit {
  let n = arr.length()
  if n <= 1 {
    return
  }
  let buf : Array[EarcutNode] = Array::make(n, arr[0])
  fn merge(lo : Int, mid : Int, hi : Int) -> Unit {
    let mut i = lo
    let mut j = mid
    let mut k = lo
    while i < mid && j < hi {
      if cmp(arr[j], arr[i]) < 0 {
        buf[k] = arr[j]
        j += 1
      } else {
        // 相等取左半,保证稳定
        buf[k] = arr[i]
        i += 1
      }
      k += 1
    }
    while i < mid {
      buf[k] = arr[i]
      i += 1
      k += 1
    }
    while j < hi {
      buf[k] = arr[j]
      j += 1
      k += 1
    }
    let mut t = lo
    while t < hi {
      arr[t] = buf[t]
      t += 1
    }
  }
  let mut width = 1
  while width < n {
    let mut lo = 0
    while lo < n {
      let mid = if lo + width < n { lo + width } else { n }
      let hi = if lo + 2 * width < n { lo + 2 * width } else { n }
      merge(lo, mid, hi)
      lo += 2 * width
    }
    width *= 2
  }
}

///| 找孔与外环之间的桥接点并连接(JS eliminateHole)
fn eliminate_hole(
  hole : EarcutNode,
  outer_node_in : EarcutNode?,
) -> EarcutNode? {
  let bridge = find_hole_bridge(hole, outer_node_in.unwrap())
  match bridge {
    None => outer_node_in
    Some(br) => {
      let bridge_reverse = split_polygon(br, hole)
      // 修掉切口附近的共线点
      ignore(filter_points(Some(bridge_reverse), bridge_reverse.next))
      filter_points(Some(br), br.next)
    }
  }
}

///| David Eberly 算法:找孔左端点向左的射线与外环的桥接(JS findHoleBridge)
fn find_hole_bridge(
  hole : EarcutNode,
  outer_node : EarcutNode,
) -> EarcutNode? {
  let mut p = outer_node
  let hx = hole.x
  let hy = hole.y
  let mut qx = double_neg_infinity()
  let mut m : EarcutNode = outer_node
  let mut has_m = false
  // 找从孔最左点向左的射线相交的段;除非相交于顶点,否则取段上 x 较小
  // 的端点作为候选连接点
  if node_equals(hole, p) {
    return Some(p)
  }
  while true {
    if node_equals(hole, p.next.unwrap()) {
      return p.next
    } else if hy <= p.y &&
      hy >= p.next.unwrap().y &&
      p.next.unwrap().y != p.y {
      let x = p.x +
        (hy - p.y) *
        (p.next.unwrap().x - p.x) /
        (p.next.unwrap().y - p.y)
      if x <= hx && x > qx {
        qx = x
        m = if p.x < p.next.unwrap().x { p } else { p.next.unwrap() }
        has_m = true
        // 孔恰触外环段:取最左端点
        if x == hx {
          return Some(m)
        }
      }
    }
    p = p.next.unwrap()
    if physical_equal(p, outer_node) {
      break
    }
  }
  if !(has_m) {
    return None
  }
  // 在(孔点, 段交点, 端点)三角形内找点:无点则连接合法,否则取与射线
  // 夹角最小的点作连接点(平局比 x,再平局比扇形包含)
  let stop = m
  let mx = m.x
  let my = m.y
  let mut tan_min = double_infinity()
  p = m
  while true {
    if hx >= p.x &&
      p.x >= mx &&
      hx != p.x &&
      point_in_triangle(
        if hy < my { hx } else { qx },
        hy,
        mx,
        my,
        if hy < my { qx } else { hx },
        hy,
        p.x,
        p.y,
      ) {
      let tan = (hy - p.y).abs() / (hx - p.x)
      // tangential
      if locally_inside(p, hole) &&
        (
          tan < tan_min ||
          (
            tan == tan_min &&
            (
              p.x > m.x || (p.x == m.x && sector_contains_sector(m, p))
            )
          )
        ) {
        m = p
        tan_min = tan
      }
    }
    p = p.next.unwrap()
    if physical_equal(p, stop) {
      break
    }
  }
  Some(m)
}

///| 同坐标系下顶点 m 的扇形是否包含顶点 p 的扇形(JS sectorContainsSector)
fn sector_contains_sector(m : EarcutNode, p : EarcutNode) -> Bool {
  node_area(m.prev.unwrap(), m, p.prev.unwrap()) < 0.0 &&
  node_area(p.next.unwrap(), m, m.next.unwrap()) < 0.0
}

///| 把多边形结点按 z-order 互链(JS indexCurve)
fn index_curve(
  start : EarcutNode,
  min_x : Double,
  min_y : Double,
  inv_size : Double,
) -> Unit {
  let mut p = start
  while true {
    if p.z == 0 {
      p.z = z_order(p.x, p.y, min_x, min_y, inv_size)
    }
    p.prev_z = p.prev
    p.next_z = p.next
    p = p.next.unwrap()
    if physical_equal(p, start) {
      break
    }
  }
  p.prev_z.unwrap().next_z = None
  p.prev_z = None
  ignore(sort_linked(p))
}

///| Simon Tatham 链表归并排序,按 z-order 侧链排(JS sortLinked;
///| http://www.chiark.greenend.org.uk/~sgtatham/algorithms/listsort.html)
fn sort_linked(start : EarcutNode) -> EarcutNode {
  let mut list : EarcutNode? = Some(start)
  let mut num_merges : Int = 0
  let mut in_size = 1
  // JS do {...} while (numMerges > 1)
  while true {
    let mut p = list
    list = None
    let mut tail : EarcutNode? = None
    num_merges = 0
    while p is Some(pn) {
      num_merges += 1
      let mut q : EarcutNode? = Some(pn)
      let mut p_size = 0
      for _ in 0..<in_size {
        p_size += 1
        // JS:pSize++; q = q.nextZ; if (!q) break; —— 必须先推进再判空,
        // 与 JS 同序;若把判空放到下一迭代开头,p_size 会在链尾不足
        // in_size 时多计 1(末 run 提前取空 → panic),记档
        match q {
          Some(qn) => q = qn.next_z
          None => break
        }
        if q is None {
          break
        }
      }
      let mut q_size = in_size
      while p_size > 0 || (q_size > 0 && q is Some(_)) {
        // JS:pSize!==0 && (qSize===0 || !q || p.z <= q.z) 时取 p,否则取 q
        let take_p = p is Some(pv) &&
          p_size != 0 &&
          (q_size == 0 || q is None || pv.z <= q.unwrap().z)
        let e = if take_p {
          let en = p.unwrap()
          p = en.next_z
          p_size -= 1
          en
        } else {
          let en = q.unwrap()
          q = en.next_z
          q_size -= 1
          en
        }
        match tail {
          Some(t) => t.next_z = Some(e)
          None => list = Some(e)
        }
        e.prev_z = tail
        tail = Some(e)
      }
      p = q
    }
    tail.unwrap().next_z = None
    in_size *= 2
    if num_merges <= 1 {
      break
    }
  }
  list.unwrap()
}

///| 由坐标与包围盒逆尺寸算 z-order 值(JS zOrder,32 位穿插位运算逐字)
fn z_order(
  x_in : Double,
  y_in : Double,
  min_x : Double,
  min_y : Double,
  inv_size : Double,
) -> Int {
  // 坐标变换到非负 15 位整数域(JS |0 截断;本算法值域内为非负小值,
  // 截断语义一致)
  let mut x = ((x_in - min_x) * inv_size).to_int()
  let mut y = ((y_in - min_y) * inv_size).to_int()
  x = (x | (x << 8)) & 0x00FF00FF
  x = (x | (x << 4)) & 0x0F0F0F0F
  x = (x | (x << 2)) & 0x33333333
  x = (x | (x << 1)) & 0x55555555
  y = (y | (y << 8)) & 0x00FF00FF
  y = (y | (y << 4)) & 0x0F0F0F0F
  y = (y | (y << 2)) & 0x33333333
  y = (y | (y << 1)) & 0x55555555
  x | (y << 1)
}

///| 找环上最左结点(JS getLeftmost;x 平局取 y 小者)
fn get_leftmost(start : EarcutNode) -> EarcutNode {
  let mut p = start
  let mut leftmost = start
  while true {
    if p.x < leftmost.x || (p.x == leftmost.x && p.y < leftmost.y) {
      leftmost = p
    }
    p = p.next.unwrap()
    if physical_equal(p, start) {
      break
    }
  }
  leftmost
}

///| 点是否在凸三角形内(JS pointInTriangle)
fn point_in_triangle(
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
  cx : Double,
  cy : Double,
  px : Double,
  py : Double,
) -> Bool {
  (cx - px) * (ay - py) >= (ax - px) * (cy - py) &&
  (ax - px) * (by - py) >= (bx - px) * (ay - py) &&
  (bx - px) * (cy - py) >= (cx - px) * (by - py)
}

///| 点在凸三角形内且不等于三角形首点(JS pointInTriangleExceptFirst)
fn point_in_triangle_except_first(
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
  cx : Double,
  cy : Double,
  px : Double,
  py : Double,
) -> Bool {
  !(ax == px && ay == py) &&
  point_in_triangle(ax, ay, bx, by, cx, cy, px, py)
}

///| 两结点间对角线是否合法(落在多边形内部)(JS isValidDiagonal)
fn is_valid_diagonal(a : EarcutNode, b : EarcutNode) -> Bool {
  a.next.unwrap().i != b.i &&
  a.prev.unwrap().i != b.i &&
  !(intersects_polygon(a, b)) &&
  // 不与其它边相交
  (
    (
      locally_inside(a, b) &&
      locally_inside(b, a) &&
      middle_inside(a, b) &&
      // 局部可见
      (
        node_area(a.prev.unwrap(), a, b.prev.unwrap()) != 0.0 ||
        node_area(a, b.prev.unwrap(), b) != 0.0
      )
      // 不产生反向扇形
    ) ||
    (
      // 零长对角线特例
      node_equals(a, b) &&
      node_area(a.prev.unwrap(), a, a.next.unwrap()) > 0.0 &&
      node_area(b.prev.unwrap(), b, b.next.unwrap()) > 0.0
    )
  )
}

///| 两线段是否相交(JS intersects)
fn intersects(
  p1 : EarcutNode,
  q1 : EarcutNode,
  p2 : EarcutNode,
  q2 : EarcutNode,
) -> Bool {
  let o1 = sign_d(node_area(p1, q1, p2))
  let o2 = sign_d(node_area(p1, q1, q2))
  let o3 = sign_d(node_area(p2, q2, p1))
  let o4 = sign_d(node_area(p2, q2, q1))
  if o1 != o2 && o3 != o4 {
    return true
  }
  // 一般情形
  if o1 == 0 && on_segment(p1, p2, q1) {
    return true
  }
  // p1,q1,p2 共线且 p2 在 p1q1 上
  if o2 == 0 && on_segment(p1, q2, q1) {
    return true
  }
  // p1,q1,q2 共线且 q2 在 p1q1 上
  if o3 == 0 && on_segment(p2, p1, q2) {
    return true
  }
  // p2,q2,p1 共线且 p1 在 p2q2 上
  if o4 == 0 && on_segment(p2, q1, q2) {
    return true
  }
  // p2,q2,q1 共线且 q1 在 p2q2 上
  false
}

///| 共线三点 p,q,r 中 q 是否在线段 pr 上(JS onSegment)
fn on_segment(p : EarcutNode, q : EarcutNode, r : EarcutNode) -> Bool {
  q.x <= max_double(p.x, r.x) &&
  q.x >= min_double(p.x, r.x) &&
  q.y <= max_double(p.y, r.y) &&
  q.y >= min_double(p.y, r.y)
}

///| 数值符号(JS sign:+1/-1/0)
fn sign_d(num : Double) -> Int {
  if num > 0.0 {
    1
  } else if num < 0.0 {
    -1
  } else {
    0
  }
}

///| 对角线是否与多边形任何边相交(JS intersectsPolygon)
fn intersects_polygon(a : EarcutNode, b : EarcutNode) -> Bool {
  let mut p = a
  while true {
    if p.i != a.i &&
      p.next.unwrap().i != a.i &&
      p.i != b.i &&
      p.next.unwrap().i != b.i &&
      intersects(p, p.next.unwrap(), a, b) {
      return true
    }
    p = p.next.unwrap()
    if physical_equal(p, a) {
      break
    }
  }
  false
}

///| 对角线是否局部落在多边形内(JS locallyInside)
fn locally_inside(a : EarcutNode, b : EarcutNode) -> Bool {
  if node_area(a.prev.unwrap(), a, a.next.unwrap()) < 0.0 {
    node_area(a, b, a.next.unwrap()) >= 0.0 &&
    node_area(a, a.prev.unwrap(), b) >= 0.0
  } else {
    node_area(a, b, a.prev.unwrap()) < 0.0 ||
    node_area(a, a.next.unwrap(), b) < 0.0
  }
}

///| 对角线中点是否在多边形内(JS middleInside)
fn middle_inside(a : EarcutNode, b : EarcutNode) -> Bool {
  let mut p = a
  let mut inside = false
  let px = (a.x + b.x) / 2
  let py = (a.y + b.y) / 2
  while true {
    if ((p.y > py) != (p.next.unwrap().y > py)) &&
      p.next.unwrap().y != p.y &&
      (
        px <
        (p.next.unwrap().x - p.x) *
        (py - p.y) /
        (p.next.unwrap().y - p.y) +
        p.x
      ) {
      inside = !(inside)
    }
    p = p.next.unwrap()
    if physical_equal(p, a) {
      break
    }
  }
  inside
}

///| 桥接两顶点:同环则分裂成两环,孔与外环则并成一环(JS splitPolygon)
fn split_polygon(a : EarcutNode, b : EarcutNode) -> EarcutNode {
  let a2 = create_node(a.i, a.x, a.y)
  let b2 = create_node(b.i, b.x, b.y)
  let an = a.next.unwrap()
  let bp = b.prev.unwrap()
  a.next = Some(b)
  b.prev = Some(a)
  a2.next = Some(an)
  an.prev = Some(a2)
  b2.next = Some(a2)
  a2.prev = Some(b2)
  bp.next = Some(b2)
  b2.prev = Some(bp)
  b2
}

///| 多边形面积与三角剖分面积之相对偏差(r186 验证剖分正确性;
///| mapbox/earcut v3 与 r186 Earcut 之外的 lib 层均导出此函数,
///| 这里同为 pub 供对拍测试核验剖分正确性)
pub fn earcut_deviation(
  data : Array[Double],
  hole_indices : Array[Int]?,
  dim : Int,
  triangles : Array[Int],
) -> Double {
  let has_holes = hole_indices is Some(his) && his.length() > 0
  let outer_len = if has_holes {
    (hole_indices.unwrap()[0]) * dim
  } else {
    data.length()
  }
  let mut polygon_area = signed_area(data, 0, outer_len, dim).abs()
  if has_holes {
    let his = hole_indices.unwrap()
    let len = his.length()
    for i in 0..<len {
      let start = his[i] * dim
      let end = if i < len - 1 { his[i + 1] * dim } else { data.length() }
      polygon_area -= signed_area(data, start, end, dim).abs()
    }
  }
  let mut triangles_area = 0.0
  let mut i = 0
  while i < triangles.length() {
    let a = triangles[i] * dim
    let b = triangles[i + 1] * dim
    let c = triangles[i + 2] * dim
    triangles_area += (
      (data[a] - data[c]) * (data[b + 1] - data[a + 1]) -
      (data[a] - data[b]) * (data[c + 1] - data[a + 1])
    ).abs()
    i += 3
  }
  if polygon_area == 0.0 && triangles_area == 0.0 {
    0.0
  } else {
    ((triangles_area - polygon_area) / polygon_area).abs()
  }
}

///| 鞋带式有向面积 ×2(JS signedArea)
fn signed_area(
  data : Array[Double],
  start : Int,
  end : Int,
  dim : Int,
) -> Double {
  let mut sum = 0.0
  let mut j = end - dim
  let mut i = start
  while i < end {
    sum += (data[j] - data[i]) * (data[i + 1] + data[j + 1])
    j = i
    i += dim
  }
  sum
}

///| 双精度较小值(math3d 同名私有助手等式;包内独立一份)
fn min_double(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///| 双精度较大值(math3d 同名私有助手等式)
fn max_double(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///| +∞(等价 moonbitlang/core/double 的 infinity 位型)
fn double_infinity() -> Double {
  0x7FF0000000000000L.reinterpret_as_double()
}

///| −∞(等价 moonbitlang/core/double 的 neg_infinity 位型)
fn double_neg_infinity() -> Double {
  0xFFF0000000000000L.reinterpret_as_double()
}
