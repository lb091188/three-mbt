// three.js r186 src/extras/core/Curve.js(517 行)算法面直译:getPoint 抽象 +
// getLengths 弧长表 + getUtoTmapping 二分/线性插值 + getPointAt/getTangent/
// getTangentAt/getPoints/getSpacedPoints + computeFrenetFrames(3D 曲线标架,
// Tube/Extrude 关键前置)。
//
// 【trait 设计记档】MoonBit 无继承,拆 Curve2(返回 Vector2)/Curve3(返回
// Vector3)两个 trait:get_point 必实现,公共算法(弧长表/参数化映射/采样/
// 切向)以 trait 默认方法承接(moonc 支持 `impl Trait with fn` 默认实现,
// 具体类型按需覆写,如 LineCurve 覆写 get_point_at/get_tangent/get_tangent_at);
// 两 trait 返回类型不同,公共算法体各留一份(约 40 行 ×2),换来调用侧与
// three.js 同形的 curve.get_point_at(u) 方法风格。compute_frenet_frames 仅
// Curve3。clone/copy/toJSON/fromJSON 序列化面不在本批范围。
//
// 【弧长缓存取舍记档】r186 把弧长表挂 this.cacheArcLengths 可变缓存,以
// needsUpdate/updateArcLengths 失效;不可变风格下选择牺牲缓存每次纯计算:
// 数值语义与 r186 逐位一致(缓存是纯性能优化),且天然免除失效陷阱,
// updateArcLengths 语义随之坍缩为无操作(不再单列 API)。divisions 由
// 调用方显式传入(MoonBit 无默认参数);r186 默认 getPoints(5)/
// getSpacedPoints(5)/getLengths(this.arcLengthDivisions=200),u→t 弧长
// 映射按 200,见 ARC_LENGTH_DIVISIONS。

///| r186 Curve.arcLengthDivisions 默认值(getLengths/getUtoTmapping 用)
pub const ARC_LENGTH_DIVISIONS : Int = 200

///| 2D 曲线抽象(r186 Curve 的 Vector2 族):get_point 必实现,余为算法面
pub trait Curve2 {
  ///| 曲线插值点(t ∈ [0,1];r186 getPoint)
  fn get_point(Self, Double) -> @math3d.Vector2
  ///| 累积弧长表(r186 getLengths(divisions),divisions+1 个元素)
  fn get_lengths(Self, Int) -> Array[Double] = _
  ///| 总弧长(r186 getLength = getLengths(200) 末元素)
  fn get_length(Self) -> Double = _
  ///| 弧长参数化 u→t(r186 getUtoTmapping(u, distance):distance 非空且
  ///| 真值(非 0 非 NaN)时以其为目标弧长,否则目标弧长 = u×总长)
  fn get_uto_t_mapping(Self, Double, Double?) -> Double = _
  ///| 等距采样点(r186 getPointAt:先 u→t 映射再 get_point)
  fn get_point_at(Self, Double) -> @math3d.Vector2 = _
  ///| 按 t 均匀分采样点(r186 getPoints(divisions))
  fn get_points(Self, Int) -> Array[@math3d.Vector2] = _
  ///| 等距采样点表(r186 getSpacedPoints:走 get_point_at)
  fn get_spaced_points(Self, Int) -> Array[@math3d.Vector2] = _
  ///| 单位切向(r186 getTangent:±0.0001 差分近似)
  fn get_tangent(Self, Double) -> @math3d.Vector2 = _
  ///| 等距切向(r186 getTangentAt)
  fn get_tangent_at(Self, Double) -> @math3d.Vector2 = _
  ///| 单曲线在 CurvePath 里的采样分辨率(r186 CurvePath.getPoints 的
  ///| 类型三元组:椭圆曲线 divisions×2、直线曲线 1、样条曲线
  ///| divisions×点数、其余 divisions)。【最小附加补全记档】CurvePath
  ///| 持 Array[Curve2] 无法做类型下行的 isEllipseCurve 等旗标查询,
  ///| r186 的三元组分辨率策略收拢为各曲线类按需覆写的单个面方法,
  ///| 对既有曲线行为零变化(仅默认实现=divisions)
  fn get_points_resolution(Self, Int) -> Int = _
}

///| 3D 曲线抽象(r186 Curve 的 Vector3 族;含 Frenet 标架)
pub trait Curve3 {
  ///| 曲线插值点(t ∈ [0,1];r186 getPoint)
  fn get_point(Self, Double) -> @math3d.Vector3
  ///| 累积弧长表(r186 getLengths(divisions))
  fn get_lengths(Self, Int) -> Array[Double] = _
  ///| 总弧长(r186 getLength)
  fn get_length(Self) -> Double = _
  ///| 弧长参数化 u→t(r186 getUtoTmapping(u, distance))
  fn get_uto_t_mapping(Self, Double, Double?) -> Double = _
  ///| 等距采样点(r186 getPointAt)
  fn get_point_at(Self, Double) -> @math3d.Vector3 = _
  ///| 按 t 均匀分采样点(r186 getPoints(divisions))
  fn get_points(Self, Int) -> Array[@math3d.Vector3] = _
  ///| 等距采样点表(r186 getSpacedPoints)
  fn get_spaced_points(Self, Int) -> Array[@math3d.Vector3] = _
  ///| 单位切向(r186 getTangent)
  fn get_tangent(Self, Double) -> @math3d.Vector3 = _
  ///| 等距切向(r186 getTangentAt)
  fn get_tangent_at(Self, Double) -> @math3d.Vector3 = _
  ///| Frenet 标架(r186 computeFrenetFrames(segments, closed);标架逐字)
  fn compute_frenet_frames(
    Self,
    Int,
    Bool,
  ) -> FrenetFrames = _
  ///| 是否为 CatmullRomCurve3(r186 isCatmullRomCurve3 旗标;
  ///| ExtrudeGeometry 沿路径挤出时据此取 closed 字段闭合帧)。
  ///| 【最小附加补全记档】同上:泛型 [T : Curve3] 无法下行取 closed,
  ///| 旗标收拢为默认 false 的 trait 面,CatmullRomCurve3 覆写
  fn is_catmull_rom_curve3(Self) -> Bool = _
  ///| 曲线是否闭合(r186 closed 字段;仅 CatmullRomCurve3 覆写为字段值,
  ///| 其余曲线默认 false —— 与各曲线类无 closed 概念一致)
  fn is_closed(Self) -> Bool = _
}

///| Frenet 标架组(r186 computeFrenetFrames 返回的
///| {tangents, normals, binormals})
pub(all) struct FrenetFrames {
  tangents : Array[@math3d.Vector3]
  normals : Array[@math3d.Vector3]
  binormals : Array[@math3d.Vector3]
} derive(Debug)

pub extend FrenetFrames with Debug::{to_repr}

// ---------------------------------------------------------------------------
// Curve2 默认算法(r186 Curve 同名方法逐字;与 Curve3 仅向量维度不同)
// ---------------------------------------------------------------------------

impl Curve2 with fn get_lengths(
  self,
  divisions : Int,
) -> Array[Double] {
  // r186 getLengths:逐段弦长累积(缓存取舍见文件头记记档)
  let cache : Array[Double] = [0.0]
  let mut last = self.get_point(0.0)
  let mut sum = 0.0
  for p in 1..=divisions {
    let current = self.get_point(p.to_double() / divisions.to_double())
    sum += current.distance_to(last)
    cache.push(sum)
    last = current
  }
  cache
}

impl Curve2 with fn get_length(self) -> Double {
  let lengths = self.get_lengths(ARC_LENGTH_DIVISIONS)
  lengths[lengths.length() - 1]
}

impl Curve2 with fn get_uto_t_mapping(
  self,
  u : Double,
  distance : Double?,
) -> Double {
  uto_t_mapping(self.get_lengths(ARC_LENGTH_DIVISIONS), u, distance)
}

impl Curve2 with fn get_point_at(
  self,
  u : Double,
) -> @math3d.Vector2 {
  let t = self.get_uto_t_mapping(u, None)
  self.get_point(t)
}

impl Curve2 with fn get_points(
  self,
  divisions : Int,
) -> Array[@math3d.Vector2] {
  let points : Array[@math3d.Vector2] = []
  for d in 0..=divisions {
    points.push(self.get_point(d.to_double() / divisions.to_double()))
  }
  points
}

impl Curve2 with fn get_spaced_points(
  self,
  divisions : Int,
) -> Array[@math3d.Vector2] {
  // 走 get_point_at(u) 的等距采样
  let points : Array[@math3d.Vector2] = []
  for d in 0..=divisions {
    points.push(self.get_point_at(d.to_double() / divisions.to_double()))
  }
  points
}

impl Curve2 with fn get_tangent(
  self,
  t : Double,
) -> @math3d.Vector2 {
  // 派生类未实现切向导数时,用小 δ 差分近似(r186 getTangent)
  let delta = 0.0001
  let mut t1 = t - delta
  let mut t2 = t + delta
  // 越界封端
  if t1 < 0.0 {
    t1 = 0.0
  }
  if t2 > 1.0 {
    t2 = 1.0
  }
  let pt1 = self.get_point(t1)
  let pt2 = self.get_point(t2)
  pt2.sub(pt1).normalize()
}

impl Curve2 with fn get_tangent_at(
  self,
  u : Double,
) -> @math3d.Vector2 {
  let t = self.get_uto_t_mapping(u, None)
  self.get_tangent(t)
}

///| Curve2.get_points_resolution 默认:divisions(r186 三元组的兜底分支)
impl Curve2 with fn get_points_resolution(
  _self,
  divisions : Int,
) -> Int {
  divisions
}

// ---------------------------------------------------------------------------
// Curve3 默认算法(r186 Curve 同名方法逐字)
// ---------------------------------------------------------------------------

impl Curve3 with fn get_lengths(
  self,
  divisions : Int,
) -> Array[Double] {
  let cache : Array[Double] = [0.0]
  let mut last = self.get_point(0.0)
  let mut sum = 0.0
  for p in 1..=divisions {
    let current = self.get_point(p.to_double() / divisions.to_double())
    sum += current.distance_to(last)
    cache.push(sum)
    last = current
  }
  cache
}

impl Curve3 with fn get_length(self) -> Double {
  let lengths = self.get_lengths(ARC_LENGTH_DIVISIONS)
  lengths[lengths.length() - 1]
}

impl Curve3 with fn get_uto_t_mapping(
  self,
  u : Double,
  distance : Double?,
) -> Double {
  uto_t_mapping(self.get_lengths(ARC_LENGTH_DIVISIONS), u, distance)
}

impl Curve3 with fn get_point_at(
  self,
  u : Double,
) -> @math3d.Vector3 {
  let t = self.get_uto_t_mapping(u, None)
  self.get_point(t)
}

impl Curve3 with fn get_points(
  self,
  divisions : Int,
) -> Array[@math3d.Vector3] {
  let points : Array[@math3d.Vector3] = []
  for d in 0..=divisions {
    points.push(self.get_point(d.to_double() / divisions.to_double()))
  }
  points
}

impl Curve3 with fn get_spaced_points(
  self,
  divisions : Int,
) -> Array[@math3d.Vector3] {
  let points : Array[@math3d.Vector3] = []
  for d in 0..=divisions {
    points.push(self.get_point_at(d.to_double() / divisions.to_double()))
  }
  points
}

impl Curve3 with fn get_tangent(
  self,
  t : Double,
) -> @math3d.Vector3 {
  let delta = 0.0001
  let mut t1 = t - delta
  let mut t2 = t + delta
  if t1 < 0.0 {
    t1 = 0.0
  }
  if t2 > 1.0 {
    t2 = 1.0
  }
  let pt1 = self.get_point(t1)
  let pt2 = self.get_point(t2)
  pt2.sub(pt1).normalize()
}

impl Curve3 with fn get_tangent_at(
  self,
  u : Double,
) -> @math3d.Vector3 {
  let t = self.get_uto_t_mapping(u, None)
  self.get_tangent(t)
}

///| Curve3.is_catmull_rom_curve3 默认 false(r186 未标记曲线同理)
impl Curve3 with fn is_catmull_rom_curve3(_self) -> Bool {
  false
}

///| Curve3.is_closed 默认 false(r186 仅 CatmullRomCurve3 有 closed)
impl Curve3 with fn is_closed(_self) -> Bool {
  false
}

impl Curve3 with fn compute_frenet_frames(
  self,
  segments : Int,
  closed : Bool,
) -> FrenetFrames {
  // see http://www.cs.indiana.edu/pub/techreports/TR425.pdf
  let tangents : Array[@math3d.Vector3] = []
  let normals : Array[@math3d.Vector3] = []
  let binormals : Array[@math3d.Vector3] = []
  // 逐段算切向
  for i in 0..=segments {
    let u = i.to_double() / segments.to_double()
    tangents.push(self.get_tangent_at(u))
  }
  // 选与首切向垂直、且落在切向最小组件方向的初始法向
  normals.push(@math3d.Vector3::zero())
  binormals.push(@math3d.Vector3::zero())
  let mut min = 1.7976931348623157e308
  // Number.MAX_VALUE
  let tx = tangents[0].x.abs()
  let ty = tangents[0].y.abs()
  let tz = tangents[0].z.abs()
  let mut normal = @math3d.Vector3::zero()
  if tx <= min {
    min = tx
    normal = @math3d.Vector3::unit_x()
  }
  if ty <= min {
    min = ty
    normal = @math3d.Vector3::unit_y()
  }
  if tz <= min {
    normal = @math3d.Vector3::unit_z()
  }
  let vec = tangents[0].cross(normal).normalize()
  normals[0] = tangents[0].cross(vec)
  binormals[0] = tangents[0].cross(normals[0])
  // 逐段传播缓变法向/副法向
  for i in 1..=segments {
    normals.push(normals[i - 1])
    binormals.push(binormals[i - 1])
    let v = tangents[i - 1].cross(tangents[i])
    // 不可变 Vector3 与 clone 等价
    if v.length() > 2.220446049250313e-16 {
      // Number.EPSILON
      let vn = v.normalize()
      // clamp 防浮点误差导致 acos 越界
      let theta = @math.acos(
        @math3d.MathUtils::clamp(tangents[i - 1].dot(tangents[i]), -1.0, 1.0),
      )
      normals[i] = @math3d.Matrix4::make_rotation_axis(vn, theta).apply_point(
        normals[i],
      )
    }
    binormals[i] = tangents[i].cross(normals[i])
  }
  // 闭合曲线:后处理让首尾法向一致(含首法向乘子语义)
  if closed {
    let mut theta = @math.acos(
      @math3d.MathUtils::clamp(normals[0].dot(normals[segments]), -1.0, 1.0),
    )
    theta = theta / segments.to_double()
    if tangents[0].dot(normals[0].cross(normals[segments])) > 0.0 {
      theta = -theta
    }
    for i in 1..=segments {
      // 每帧微扭一点
      normals[i] = @math3d.Matrix4::make_rotation_axis(
          tangents[i],
          theta * i.to_double(),
        ).apply_point(normals[i])
      binormals[i] = tangents[i].cross(normals[i])
    }
  }
  { tangents, normals, binormals }
}

///| 弧长表上的 u→t 映射(r186 getUtoTmapping 核心:目标弧长处二分 +
///| 段内线性插值;distance 给出时直接以 distance 为目标弧长 —— r186
///| `if ( distance )` 真值语义:null/0/NaN 均回落 u×总长分支,逐字对齐)
///| pub 供 curve_path.mbt 的 CurvePath 弧长化方法复用(同包跨文件)
pub fn uto_t_mapping(
  arc_lengths : Array[Double],
  u : Double,
  distance : Double?,
) -> Double {
  let il = arc_lengths.length()
  // 目标弧长(r186 if (distance) 的真值判定)
  let target_arc_length = match distance {
    Some(d) if d != 0.0 && !d.is_nan() => d
    _ => u * arc_lengths[il - 1]
  }
  // 二分找小于目标弧长的最大下标
  let mut low = 0
  let mut high = il - 1
  let mut i = 0
  while low <= high {
    // Math.floor(low + (high-low)/2):防溢出写法(JS 注释同)
    i = (low.to_double() + (high.to_double() - low.to_double()) / 2.0)
      .floor()
      .to_int()
    let comparison = arc_lengths[i] - target_arc_length
    if comparison < 0.0 {
      low = i + 1
    } else if comparison > 0.0 {
      high = i - 1
    } else {
      high = i
      break
    }
  }
  i = high
  if arc_lengths[i] == target_arc_length {
    return i.to_double() / (il - 1).to_double()
  }
  // 段内线性插值
  let length_before = arc_lengths[i]
  let length_after = arc_lengths[i + 1]
  let segment_length = length_after - length_before
  // 目标在 before/after 之间的分数位置
  let segment_fraction = (target_arc_length - length_before) / segment_length
  // 折算回 t
  (i.to_double() + segment_fraction) / (il - 1).to_double()
}
