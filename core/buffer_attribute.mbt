// three.js BufferAttribute 迁移(core 批 B):独立数据层类型,顶点属性
// (position/normal/uv/color/自定义)的 count/itemSize/normalized/version/
// usage/onUploadCallback 通用承载与全 API 面(BufferAttribute.js 直译)。
// 定位:BufferGeometry 的固定五通道(positions/normals/uvs/colors/indices
// 裸数组)是渲染器既有消费面,本类型不取代它们 —— 作为通用属性面落点
// (morph 数据槽/自定义属性/后续 glTF 量化属性等),与固定通道并存。
// 【typed-array 族承载取舍记档】three.js 九个便捷类(Float32/Float16/
// Uint32/Int32/Uint16/Int16/Uint8Clamped/Uint8/Int8 BufferAttribute)的
// 差异全在元素存储类型;MoonBit 侧以 Array[Double] 为 F32 模拟承载
// (与固定通道同口径,渲染前 f32 收窄),九类收敛为单一构造,以
// item_size/normalized 参数化表达。normalized 随之退化为数据面标志:
// three.js MathUtils.normalize/denormalize 对 Float32Array 恒等,整数族
// 的 [0,255]→[0,1] 量化存储不承载 —— get/set 全走原值。Float16 的
// half-float 编解码(extras/DataUtils)同理不在本批。
// 【裁剪记档】updateRanges/addUpdateRange/clearUpdateRanges(局部更新
// 面板,渲染器 GPU 侧增量上传的配套,消费方属后续批次)、gpuType(整型
// 数组专用)、toJSON(序列化面整体裁剪口径)、dispose(事件面)、
// Float16 覆写族 —— 均不迁;usage 九值取 StaticDraw/DynamicDraw 两值
// (Read/Copy 族无本仓消费面,按需再扩)。

///| 绘制用途(three.js StaticDrawUsage/DynamicDrawUsage 枚举对)
pub enum BufferUsage {
  StaticDraw
  DynamicDraw
}

///| 顶点属性数据层(three.js BufferAttribute)
pub(all) struct BufferAttribute {
  /// 数据本体(分量连续;F64 承载见文件头记档)
  array : Array[Double]
  /// 每顶点分量数(position/normal/color=3、uv=2、morph 权重=4…;copy
  /// 随源更新,three.js 同口径)
  mut item_size : Int
  /// 归一化标志(数据面记录;数值路径恒等,见文件头记档;copy 随源更新)
  mut normalized : Bool
  /// 版本号(needs_update 置位一次自增;three.js version)
  mut version : Int
  /// 绘制用途(three.js usage,默认 StaticDrawUsage)
  mut usage : BufferUsage
  /// 上传后回调(three.js onUploadCallback:渲染器把数组数据传 GPU 后
  /// 执行,可作 CPU 侧清理钩子;渲染器接线属后续批次)
  mut on_upload_callback : (() -> Unit)?
}

///| 构造(three.js new BufferAttribute(array, itemSize, normalized=false);
///| array 按引用持有,不拷贝 —— three.js 同语义)
pub fn BufferAttribute::make(
  array : Array[Double],
  item_size : Int,
  normalized~ : Bool = false,
) -> BufferAttribute {
  {
    array,
    item_size,
    normalized,
    version: 0,
    usage: StaticDraw,
    on_upload_callback: None,
  }
}

///| 条目数(three.js count:array.length / itemSize,派生只读)
pub fn BufferAttribute::count(self : BufferAttribute) -> Int {
  self.array.length() / self.item_size
}

///| 动态用途便捷构造(three.js 惯用法
///| `new BufferAttribute(...).setUsage(DynamicDrawUsage)` 的等价一步
///| 构造 —— 每帧改写的属性(粒子/动态折线等)标注 DynamicDraw 供
///| 渲染器按需走更新路径;渲染器消费属后续批次)
pub fn BufferAttribute::make_dynamic(
  array : Array[Double],
  item_size : Int,
  normalized~ : Bool = false,
) -> BufferAttribute {
  let a = BufferAttribute::make(array, item_size, normalized=normalized)
  a.set_usage(DynamicDraw)
  a
}

///| 置脏(three.js `needsUpdate = true` setter 的等价面:version 自增,
///| 渲染器按 version 变化触发重传)
pub fn BufferAttribute::needs_update(self : BufferAttribute) -> Unit {
  self.version = self.version + 1
}

///| 设置绘制用途(three.js setUsage;链式返回 this 改 Unit 副作用)
pub fn BufferAttribute::set_usage(
  self : BufferAttribute,
  usage : BufferUsage,
) -> Unit {
  self.usage = usage
}

///| 设置上传后回调(three.js onUpload;链式返回 this 改 Unit 副作用)
pub fn BufferAttribute::on_upload(
  self : BufferAttribute,
  callback : () -> Unit,
) -> Unit {
  self.on_upload_callback = Some(callback)
}

///| 读分量(three.js getComponent;normalized 恒等见文件头记档)
pub fn BufferAttribute::get_component(
  self : BufferAttribute,
  index : Int,
  component : Int,
) -> Double {
  self.array[index * self.item_size + component]
}

///| 写分量(three.js setComponent)
pub fn BufferAttribute::set_component(
  self : BufferAttribute,
  index : Int,
  component : Int,
  value : Double,
) -> Unit {
  self.array[index * self.item_size + component] = value
}

///| 读 x 分量(three.js getX)
pub fn BufferAttribute::get_x(self : BufferAttribute, index : Int) -> Double {
  self.array[index * self.item_size]
}

///| 读 y 分量(three.js getY)
pub fn BufferAttribute::get_y(self : BufferAttribute, index : Int) -> Double {
  self.array[index * self.item_size + 1]
}

///| 读 z 分量(three.js getZ)
pub fn BufferAttribute::get_z(self : BufferAttribute, index : Int) -> Double {
  self.array[index * self.item_size + 2]
}

///| 读 w 分量(three.js getW)
pub fn BufferAttribute::get_w(self : BufferAttribute, index : Int) -> Double {
  self.array[index * self.item_size + 3]
}

///| 写 x 分量(three.js setX)
pub fn BufferAttribute::set_x(
  self : BufferAttribute,
  index : Int,
  x : Double,
) -> Unit {
  self.array[index * self.item_size] = x
}

///| 写 y 分量(three.js setY)
pub fn BufferAttribute::set_y(
  self : BufferAttribute,
  index : Int,
  y : Double,
) -> Unit {
  self.array[index * self.item_size + 1] = y
}

///| 写 z 分量(three.js setZ)
pub fn BufferAttribute::set_z(
  self : BufferAttribute,
  index : Int,
  z : Double,
) -> Unit {
  self.array[index * self.item_size + 2] = z
}

///| 写 w 分量(three.js setW)
pub fn BufferAttribute::set_w(
  self : BufferAttribute,
  index : Int,
  w : Double,
) -> Unit {
  self.array[index * self.item_size + 3] = w
}

///| 批量写入(three.js set(value, offset=0):values 从 offset 起覆写;
///| JS TypedArray.set 越界抛 RangeError,MoonBit 侧防御性截断 ——
///| 越界部分静默丢弃,记档)
pub fn BufferAttribute::set(
  self : BufferAttribute,
  values : Array[Double],
  offset~ : Int = 0,
) -> Unit {
  for i, v in values {
    let dst = offset + i
    if dst >= 0 && dst < self.array.length() {
      self.array[dst] = v
    }
  }
}

///| 写 x/y 分量(three.js setXY)
pub fn BufferAttribute::set_xy(
  self : BufferAttribute,
  index : Int,
  x : Double,
  y : Double,
) -> Unit {
  let i = index * self.item_size
  self.array[i] = x
  self.array[i + 1] = y
}

///| 写 x/y/z 分量(three.js setXYZ)
pub fn BufferAttribute::set_xyz(
  self : BufferAttribute,
  index : Int,
  x : Double,
  y : Double,
  z : Double,
) -> Unit {
  let i = index * self.item_size
  self.array[i] = x
  self.array[i + 1] = y
  self.array[i + 2] = z
}

///| 写 x/y/z/w 分量(three.js setXYZW)
pub fn BufferAttribute::set_xyzw(
  self : BufferAttribute,
  index : Int,
  x : Double,
  y : Double,
  z : Double,
  w : Double,
) -> Unit {
  let i = index * self.item_size
  self.array[i] = x
  self.array[i + 1] = y
  self.array[i + 2] = z
  self.array[i + 3] = w
}

///| 跨属性整条拷贝(three.js copyAt:index1 目的条目、index2 源条目,
///| 按 item_size 逐分量;同属性自拷下移是经典用法)
pub fn BufferAttribute::copy_at(
  self : BufferAttribute,
  index1 : Int,
  attribute : BufferAttribute,
  index2 : Int,
) -> Unit {
  let i1 = index1 * self.item_size
  let i2 = index2 * attribute.item_size
  for i in 0..<self.item_size {
    self.array[i1 + i] = attribute.array[i2 + i]
  }
}

///| 从源属性拷入全部面(three.js copy:数组深拷,itemSize/normalized/
///| usage 随行;version 不拷 —— three.js 同口径)
pub fn BufferAttribute::copy(
  self : BufferAttribute,
  source : BufferAttribute,
) -> Unit {
  self.array.clear()
  for v in source.array {
    self.array.push(v)
  }
  self.item_size = source.item_size
  self.normalized = source.normalized
  self.usage = source.usage
}

///| 克隆(three.js clone:new(array, itemSize) + copy,数组隔离)
pub fn BufferAttribute::clone(self : BufferAttribute) -> BufferAttribute {
  let a = BufferAttribute::make(
    Array::make(self.array.length(), 0.0),
    self.item_size,
    normalized=self.normalized,
  )
  a.copy(self)
  a
}

///| 施加 3x3 矩阵(three.js applyMatrix3:item_size=2 按二维向量、
///| item_size=3 按三维向量,其余尺寸不动)
pub fn BufferAttribute::apply_matrix3(
  self : BufferAttribute,
  m : @math3d.Matrix3,
) -> Unit {
  if self.item_size == 2 {
    for i in 0..<self.count() {
      let x = self.array[i * 2]
      let y = self.array[i * 2 + 1]
      // three.js Vector2.applyMatrix3(不含平移行)
      self.array[i * 2] = m.e[0] * x + m.e[3] * y
      self.array[i * 2 + 1] = m.e[1] * x + m.e[4] * y
    }
  } else if self.item_size == 3 {
    for i in 0..<self.count() {
      let v = @math3d.Vector3::new(
        self.array[i * 3],
        self.array[i * 3 + 1],
        self.array[i * 3 + 2],
      )
      let r = m.apply(v)
      self.array[i * 3] = r.x
      self.array[i * 3 + 1] = r.y
      self.array[i * 3 + 2] = r.z
    }
  }
}

///| 施加 4x4 矩阵,点语义(three.js applyMatrix4:item_size=3,逐点
///| 全变换含 w 除;其余尺寸不动)
pub fn BufferAttribute::apply_matrix4(
  self : BufferAttribute,
  m : @math3d.Matrix4,
) -> Unit {
  if self.item_size != 3 {
    return
  }
  for i in 0..<self.count() {
    let v = @math3d.Vector3::new(
      self.array[i * 3],
      self.array[i * 3 + 1],
      self.array[i * 3 + 2],
    )
    let r = m.apply_point(v)
    self.array[i * 3] = r.x
    self.array[i * 3 + 1] = r.y
    self.array[i * 3 + 2] = r.z
  }
}

///| 施加法线矩阵,法线语义(three.js applyNormalMatrix:3x3 变换后
///| 归一 —— Vector3.applyNormalMatrix 同式)
pub fn BufferAttribute::apply_normal_matrix(
  self : BufferAttribute,
  m : @math3d.Matrix3,
) -> Unit {
  if self.item_size != 3 {
    return
  }
  for i in 0..<self.count() {
    let v = @math3d.Vector3::new(
      self.array[i * 3],
      self.array[i * 3 + 1],
      self.array[i * 3 + 2],
    )
    let r = m.apply(v).normalize()
    self.array[i * 3] = r.x
    self.array[i * 3 + 1] = r.y
    self.array[i * 3 + 2] = r.z
  }
}

///| 施加 4x4 矩阵,方向语义(three.js transformDirection:去平移变换
///| 后归一)
pub fn BufferAttribute::transform_direction(
  self : BufferAttribute,
  m : @math3d.Matrix4,
) -> Unit {
  if self.item_size != 3 {
    return
  }
  for i in 0..<self.count() {
    let v = @math3d.Vector3::new(
      self.array[i * 3],
      self.array[i * 3 + 1],
      self.array[i * 3 + 2],
    )
    let r = m.apply_direction(v)
    self.array[i * 3] = r.x
    self.array[i * 3 + 1] = r.y
    self.array[i * 3 + 2] = r.z
  }
}

///| 逐条目归一(three.js 无独立对应面,为 BufferGeometry::normalize_normals
///| 的底层直译:item_size=3 逐法线归一、=2 逐二维归一,其余尺寸不动;
///| 零向量保持零 —— Vector3.normalize 同语义)
pub fn BufferAttribute::normalize_normals(
  self : BufferAttribute,
) -> Unit {
  if self.item_size == 2 {
    for i in 0..<self.count() {
      let x = self.array[i * 2]
      let y = self.array[i * 2 + 1]
      let len = (x * x + y * y).sqrt()
      if len > 0.0 {
        self.array[i * 2] = x / len
        self.array[i * 2 + 1] = y / len
      }
    }
  } else if self.item_size == 3 {
    for i in 0..<self.count() {
      let x = self.array[i * 3]
      let y = self.array[i * 3 + 1]
      let z = self.array[i * 3 + 2]
      let len = (x * x + y * y + z * z).sqrt()
      if len > 0.0 {
        self.array[i * 3] = x / len
        self.array[i * 3 + 1] = y / len
        self.array[i * 3 + 2] = z / len
      }
    }
  }
}
