// BufferAttribute wbtest(core 批 B):count/item_size/get/set 家族/
// copy_at 三点交叠/apply_matrix3·4/apply_normal_matrix/transform_direction/
// normalize_normals/needs_update→version/usage/on_upload/clone·copy 隔离。
// 数值基准=threejs-ref build/three.cjs(0.186.0)同输入实跑(脚本对拍,
// f32 存储容差 1e-6)+手算。

///| 数值近似(three.cjs 为 f32 存储,f64 直算差在 1e-7 量级)
fn ba_close(a : Double, b : Double) -> Bool {
  (a - b).abs() < 1.0e-6
}

///| 逐项近似
fn ba_close_arr(got : Array[Double], want : Array[Double]) -> Bool {
  if got.length() != want.length() {
    return false
  }
  let mut ok = true
  for i in 0..<got.length() {
    if !ba_close(got[i], want[i]) {
      ok = false
    }
  }
  ok
}

///| 列主序 3x3(Matrix3 无 from_array,经 identity 逐元素写入)
fn ba_m3(values : Array[Double]) -> @math3d.Matrix3 {
  let m = @math3d.Matrix3::identity()
  for i, v in values {
    m.e[i] = v
  }
  m
}

///|
test "BufferAttribute 构造/count/item_size/normalized/usage 默认" {
  let a = @core.BufferAttribute::make([1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 3)
  debug_inspect(a.count(), content="2")
  debug_inspect(a.item_size, content="3")
  debug_inspect(a.normalized, content="false")
  debug_inspect(a.version, content="0")
  match a.usage {
    @core.StaticDraw => debug_inspect(true, content="true")
    @core.DynamicDraw => debug_inspect(false, content="true")
  }
  let n = @core.BufferAttribute::make([0.0, 1.0], 2, normalized=true)
  debug_inspect(n.normalized, content="true")
  debug_inspect(n.count(), content="1")
}

///|
test "BufferAttribute get/set 家族(component/x/y/z/w/xy/xyz/xyzw/bulk)" {
  let a = @core.BufferAttribute::make(
    [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0],
    4,
  )
  debug_inspect(a.get_component(1, 2), content="7")
  debug_inspect(a.get_x(0), content="1")
  debug_inspect(a.get_y(0), content="2")
  debug_inspect(a.get_z(0), content="3")
  debug_inspect(a.get_w(0), content="4")
  debug_inspect(a.get_x(1), content="5")
  a.set_component(0, 0, 9.0)
  debug_inspect(a.get_x(0), content="9")
  a.set_x(0, 10.0)
  a.set_y(0, 20.0)
  a.set_z(0, 30.0)
  a.set_w(0, 40.0)
  debug_inspect(a.get_w(0), content="40")
  debug_inspect(a.get_z(0), content="30")
  let b = @core.BufferAttribute::make([0.0, 0.0, 0.0, 0.0, 0.0, 0.0], 3)
  b.set_xy(0, 1.5, 2.5)
  debug_inspect(b.get_x(0), content="1.5")
  debug_inspect(b.get_y(0), content="2.5")
  b.set_xyz(1, 3.0, 4.0, 5.0)
  debug_inspect(b.get_component(1, 2), content="5")
  let c = @core.BufferAttribute::make([0.0, 0.0, 0.0, 0.0], 4)
  c.set_xyzw(0, 1.0, 2.0, 3.0, 4.0)
  debug_inspect(c.get_w(0), content="4")
  // 批量 set + offset(three.js array.set(value, offset))
  c.set([7.0, 8.0], offset=2)
  debug_inspect(c.get_z(0), content="7")
  debug_inspect(c.get_w(0), content="8")
  // 越界截断(防御):尾部落空不崩
  c.set([9.0, 9.0, 9.0, 9.0, 9.0], offset=2)
  debug_inspect(c.get_x(0), content="1")
}

///|
test "BufferAttribute copy_at 三点交叠(跨属性 + 同属性下移)" {
  // 跨属性:索引集 {1,2,3} 与目的 {0,1,2} 交叠
  let src = @core.BufferAttribute::make(
    [1.0, 1.0, 1.0, 2.0, 2.0, 2.0, 3.0, 3.0, 3.0, 4.0, 4.0, 4.0],
    3,
  )
  let dst = @core.BufferAttribute::make([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], 3)
  dst.copy_at(0, src, 1)
  dst.copy_at(1, src, 2)
  dst.copy_at(2, src, 3)
  debug_inspect(
    ba_close_arr(dst.array, [2.0, 2.0, 2.0, 3.0, 3.0, 3.0, 4.0, 4.0, 4.0]),
    content="true",
  )
  // 同属性下移(three.cjs 实跑:e.copyAt(0,e,1);e.copyAt(1,e,2);e.copyAt(2,e,3))
  let e = @core.BufferAttribute::make(
    [1.0, 1.0, 1.0, 2.0, 2.0, 2.0, 3.0, 3.0, 3.0, 4.0, 4.0, 4.0],
    3,
  )
  e.copy_at(0, e, 1)
  e.copy_at(1, e, 2)
  e.copy_at(2, e, 3)
  debug_inspect(
    ba_close_arr(
      e.array,
      [2.0, 2.0, 2.0, 3.0, 3.0, 3.0, 4.0, 4.0, 4.0, 4.0, 4.0, 4.0],
    ),
    content="true",
  )
}

///|
test "BufferAttribute apply_matrix3(item 3,three.cjs 实跑)" {
  // three.cjs:new Matrix3().set(1,2,0, 3,4,0, 0,0,1) 作用于
  // [1,2,3, 4,5,6] → [5,11,3, 14,32,6];MoonBit 侧 e 为列主序
  let m = ba_m3([1.0, 3.0, 0.0, 2.0, 4.0, 0.0, 0.0, 0.0, 1.0])
  let a = @core.BufferAttribute::make([1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 3)
  a.apply_matrix3(m)
  debug_inspect(
    ba_close_arr(a.array, [5.0, 11.0, 3.0, 14.0, 32.0, 6.0]),
    content="true",
  )
  // item 2:二维向量变换(Vector2.applyMatrix3 无平移行)
  let b = @core.BufferAttribute::make([1.0, 2.0, 3.0, 4.0], 2)
  b.apply_matrix3(m)
  debug_inspect(ba_close_arr(b.array, [5.0, 11.0, 11.0, 25.0]), content="true")
  // 其他 item_size 不动
  let c = @core.BufferAttribute::make([1.0, 2.0, 3.0, 4.0], 4)
  c.apply_matrix3(m)
  debug_inspect(ba_close_arr(c.array, [1.0, 2.0, 3.0, 4.0]), content="true")
}

///|
test "BufferAttribute apply_matrix4 点语义(three.cjs 实跑)" {
  // makeScale(2,3,4) 作用于 [0,0,0, 1,0,0, 0,2,0] → [0,0,0, 2,0,0, 0,6,0]
  let a = @core.BufferAttribute::make([0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 2.0, 0.0], 3)
  a.apply_matrix4(@math3d.Matrix4::make_scale(2.0, 3.0, 4.0))
  debug_inspect(
    ba_close_arr(a.array, [0.0, 0.0, 0.0, 2.0, 0.0, 0.0, 0.0, 6.0, 0.0]),
    content="true",
  )
  // 含平移与 w 除
  let b = @core.BufferAttribute::make([1.0, 1.0, 1.0], 3)
  b.apply_matrix4(@math3d.Matrix4::make_translation(5.0, -2.0, 0.5))
  debug_inspect(ba_close_arr(b.array, [6.0, -1.0, 1.5]), content="true")
}

///|
test "BufferAttribute apply_normal_matrix(变换后归一,three.cjs 实跑)" {
  // diag(2,3,1) 作用于 [3,0,0, 0,5,0] → 归一 [1,0,0, 0,1,0]
  let m = ba_m3([2.0, 0.0, 0.0, 0.0, 3.0, 0.0, 0.0, 0.0, 1.0])
  let a = @core.BufferAttribute::make([3.0, 0.0, 0.0, 0.0, 5.0, 0.0], 3)
  a.apply_normal_matrix(m)
  debug_inspect(ba_close_arr(a.array, [1.0, 0.0, 0.0, 0.0, 1.0, 0.0]), content="true")
}

///|
test "BufferAttribute transform_direction(three.cjs 实跑)" {
  // Ry(π/2):(0,0,-1)→(-1,0,0)、(1,0,0)→(0,0,-1)(three.cjs 实跑
  // (-1,0,-6.12e-17)/(6.12e-17,0,-1),容差内)
  let a = @core.BufferAttribute::make([0.0, 0.0, -1.0, 1.0, 0.0, 0.0], 3)
  a.transform_direction(
    @math3d.Matrix4::make_rotation_axis(
      @math3d.Vector3::unit_y(),
      @math.PI / 2.0,
    ),
  )
  debug_inspect(
    ba_close_arr(a.array, [-1.0, 0.0, 0.0, 0.0, 0.0, -1.0]),
    content="true",
  )
}

///|
test "BufferAttribute normalize_normals 逐组归一(零向量保持)" {
  let a = @core.BufferAttribute::make([3.0, 0.0, 0.0, 0.0, 5.0, 0.0, 0.0, 0.0, 0.0], 3)
  a.normalize_normals()
  debug_inspect(
    ba_close_arr(a.array, [1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0]),
    content="true",
  )
  // item 2 同式
  let b = @core.BufferAttribute::make([3.0, 4.0], 2)
  b.normalize_normals()
  debug_inspect(ba_close_arr(b.array, [0.6, 0.8]), content="true")
}

///|
test "BufferAttribute needs_update→version 自增 + set_usage/on_upload" {
  let a = @core.BufferAttribute::make([0.0, 0.0, 0.0], 3)
  debug_inspect(a.version, content="0")
  a.needs_update()
  a.needs_update()
  debug_inspect(a.version, content="2")
  // DynamicDraw 经 make_dynamic 构造(three.js setUsage 惯用法一步化;
  // 变体字面量跨包只读,构造面收在主包)
  let d = @core.BufferAttribute::make_dynamic([1.0, 2.0, 3.0], 3)
  match d.usage {
    @core.StaticDraw => debug_inspect(false, content="true")
    @core.DynamicDraw => debug_inspect(true, content="true")
  }
  // on_upload 回调存储并可调用(three.js onUpload 注册语义)
  let fired : Array[String] = []
  a.on_upload(fn() { fired.push("upload") })
  match a.on_upload_callback {
    Some(cb) => {
      cb()
      debug_inspect(fired.length(), content="1")
      debug_inspect(fired[0], content="\"upload\"")
    }
    None => debug_inspect("none", content="\"some\"")
  }
}

///|
test "BufferAttribute clone/copy 隔离与随行面" {
  let a = @core.BufferAttribute::make_dynamic([1.0, 2.0, 3.0], 3)
  a.needs_update()
  let c = a.clone()
  debug_inspect(c.count(), content="1")
  debug_inspect(c.version, content="0") // version 不拷(three.js 同口径)
  match c.usage {
    @core.StaticDraw => debug_inspect(false, content="true")
    @core.DynamicDraw => debug_inspect(true, content="true")
  }
  // 数组隔离:改克隆不改本体
  c.set_x(0, 99.0)
  debug_inspect(a.get_x(0), content="1")
  debug_inspect(c.get_x(0), content="99")
  // copy:面随行 + 数组深拷
  let b = @core.BufferAttribute::make([0.0], 1)
  b.copy(a)
  debug_inspect(b.item_size, content="3")
  debug_inspect(b.count(), content="1")
  match b.usage {
    @core.StaticDraw => debug_inspect(false, content="true")
    @core.DynamicDraw => debug_inspect(true, content="true")
  }
  b.set_y(0, 42.0)
  debug_inspect(a.get_y(0), content="2")
}
