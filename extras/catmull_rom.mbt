// three.js r186 src/extras/curves/CatmullRomCurve3.js(327 行)直译:
// centripetal/chordal/catmullrom 三 curveType + tension 0.5。
// CubicPoly 三次多项式(p(s)=c0+c1·s+c2·s²+c3·s³,端点/端导数插值)与
// nonuniform 切向权重逐字;getPoint 的 intPoint/weight 类型映射按 r186
// 原式(闭合分支的负 intPoint 折返、weight===0 && intPoint===l-1 的
// 末段折叠、端点外插 2·p0−p1 / 2·p_{l−1}−p_{l−2})。
//
// r186 的 curveType 为字符串('centripetal'|'chordal'|'catmullrom'),
// 这里以 CurveType 枚举表达;r186 对未知字符串的遗留行为(沿用上次调用的
// 多项式系数)是 JS 模块级可变暂存的隐性缺陷,枚举从类型上排除,记档。

///| Catmull-Rom 曲线类型(r186 curveType 字符串的三合法值)
pub(all) enum CurveType {
  ///| 向心(默认;cusp/自交免疫,
  ///| http://www.cemyuksel.com/research/catmullrom_param/catmullrom.pdf)
  Centripetal
  ///| 弦长
  Chordal
  ///| uniform(tension 参与)
  CatmullRom
} derive(Debug)

pub extend CurveType with Debug::{to_repr}

///| 三次多项式系数(r186 CubicPoly:init 定 c0..c3 使 p(0)=x0,p(1)=x1,
///| p'(0)=t0,p'(1)=t1)
priv struct CubicPoly {
  c0 : Double
  c1 : Double
  c2 : Double
  c3 : Double
}

///| 基本系数初始化(r186 CubicPoly.init)
fn cubic_poly_init(
  x0 : Double,
  x1 : Double,
  t0 : Double,
  t1 : Double,
) -> CubicPoly {
  {
    c0: x0,
    c1: t0,
    c2: -3.0 * x0 + 3.0 * x1 - 2.0 * t0 - t1,
    c3: 2.0 * x0 - 2.0 * x1 + t0 + t1,
  }
}

///| uniform Catmull-Rom 初始化(r186 initCatmullRom:tension 加权端斜率)
fn cubic_poly_init_catmull_rom(
  x0 : Double,
  x1 : Double,
  x2 : Double,
  x3 : Double,
  tension : Double,
) -> CubicPoly {
  cubic_poly_init(x1, x2, tension * (x2 - x0), tension * (x3 - x1))
}

///| nonuniform Catmull-Rom 初始化(r186 initNonuniformCatmullRom:
///| [t1,t2] 参数化切向后重标到 [0,1])
fn cubic_poly_init_nonuniform_catmull_rom(
  x0 : Double,
  x1 : Double,
  x2 : Double,
  x3 : Double,
  dt0 : Double,
  dt1 : Double,
  dt2 : Double,
) -> CubicPoly {
  // [t1,t2] 参数化下的切向
  let mut t1 = (x1 - x0) / dt0 - (x2 - x0) / (dt0 + dt1) + (x2 - x1) / dt1
  let mut t2 = (x2 - x1) / dt1 - (x3 - x1) / (dt1 + dt2) + (x3 - x2) / dt2
  // 重标到 [0,1]
  t1 *= dt1
  t2 *= dt1
  cubic_poly_init(x1, x2, t1, t2)
}

///| 求值(r186 CubicPoly.calc)
fn cubic_poly_calc(c : CubicPoly, t : Double) -> Double {
  let t2 = t * t
  let t3 = t2 * t
  c.c0 + c.c1 * t + c.c2 * t2 + c.c3 * t3
}

///| 3D Catmull-Rom 样条曲线(r186 CatmullRomCurve3)
pub(all) struct CatmullRomCurve3 {
  ///| 定义曲线的 3D 点列
  points : Array[@math3d.Vector3]
  ///| 是否闭合
  closed : Bool
  ///| 曲线类型(默认 Centripetal)
  curve_type : CurveType
  ///| tension(uniform 型用,默认 0.5)
  tension : Double
} derive(Debug)

pub extend CatmullRomCurve3 with Debug::{to_repr}

///| 构造(r186 new CatmullRomCurve3(points, closed=false,
///| curveType='centripetal', tension=0.5);MoonBit 无默认参数,以
///| 可选标签参表达同缺省)
pub fn CatmullRomCurve3::new(
  points : Array[@math3d.Vector3],
  closed~ : Bool = false,
  curve_type~ : CurveType = Centripetal,
  tension~ : Double = 0.5,
) -> CatmullRomCurve3 {
  { points, closed, curve_type, tension }
}

pub impl Curve3 for CatmullRomCurve3 with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector3 {
  let points = self.points
  let l = points.length()
  let p = (l - (if self.closed { 0 } else { 1 })).to_double() * t
  let mut int_point = p.floor().to_int()
  let mut weight = p - int_point.to_double()
  if self.closed {
    // 负 intPoint 折返进 [1, l](r186:intPoint += intPoint > 0 ? 0 :
    // (floor(abs(intPoint)/l)+1)*l)
    if int_point <= 0 {
      int_point = int_point +
        ((int_point.abs().to_double() / l.to_double()).floor().to_int() + 1) *
        l
    }
  } else if weight == 0.0 && int_point == l - 1 {
    // t=1 末点折叠进末段
    int_point = l - 2
    weight = 1.0
  }
  // 四点窗:p1/p2 为段端,p0/p3 越界时端点外插(2·p0−p1 / 2·p_{l-1}−p_{l-2})
  let p0 = if self.closed || int_point > 0 {
    points[(int_point - 1) % l]
  } else {
    // 外插首点
    points[0].sub(points[1]).add(points[0])
  }
  let p1 = points[int_point % l]
  let p2 = points[(int_point + 1) % l]
  let p3 = if self.closed || int_point + 2 < l {
    points[(int_point + 2) % l]
  } else {
    // 外插末点
    points[l - 1].sub(points[l - 2]).add(points[l - 1])
  }
  let (px, py, pz) = match self.curve_type {
    Centripetal | Chordal => {
      // centripetal/chordal:dt 取相邻点距平方的 pow(0.25 / 0.5)
      let pow = match self.curve_type {
        Chordal => 0.5
        _ => 0.25
      }
      let mut dt0 = @math.pow(p0.distance_to_squared(p1), pow)
      let mut dt1 = @math.pow(p1.distance_to_squared(p2), pow)
      let mut dt2 = @math.pow(p2.distance_to_squared(p3), pow)
      // 重复点安全检查
      if dt1 < 1.0e-4 {
        dt1 = 1.0
      }
      if dt0 < 1.0e-4 {
        dt0 = dt1
      }
      if dt2 < 1.0e-4 {
        dt2 = dt1
      }
      (
        cubic_poly_init_nonuniform_catmull_rom(
          p0.x,
          p1.x,
          p2.x,
          p3.x,
          dt0,
          dt1,
          dt2,
        ),
        cubic_poly_init_nonuniform_catmull_rom(
          p0.y,
          p1.y,
          p2.y,
          p3.y,
          dt0,
          dt1,
          dt2,
        ),
        cubic_poly_init_nonuniform_catmull_rom(
          p0.z,
          p1.z,
          p2.z,
          p3.z,
          dt0,
          dt1,
          dt2,
        ),
      )
    }
    CatmullRom => (
      cubic_poly_init_catmull_rom(p0.x, p1.x, p2.x, p3.x, self.tension),
      cubic_poly_init_catmull_rom(p0.y, p1.y, p2.y, p3.y, self.tension),
      cubic_poly_init_catmull_rom(p0.z, p1.z, p2.z, p3.z, self.tension),
    )
  }
  @math3d.Vector3::new(
    cubic_poly_calc(px, weight),
    cubic_poly_calc(py, weight),
    cubic_poly_calc(pz, weight),
  )
}

///| isCatmullRomCurve3 旗标为真(r186 字段;ExtrudeGeometry 沿路径
///| 挤出据此判闭合;Curve3.is_catmull_rom_curve3 覆写)
pub impl Curve3 for CatmullRomCurve3 with fn is_catmull_rom_curve3(
  _self : CatmullRomCurve3,
) -> Bool {
  true
}

///| closed 字段(r186;Curve3.is_closed 覆写)
pub impl Curve3 for CatmullRomCurve3 with fn is_closed(
  self : CatmullRomCurve3,
) -> Bool {
  self.closed
}

pub extend CatmullRomCurve3 with Curve3::{
  get_point,
  get_lengths,
  get_length,
  get_uto_t_mapping,
  get_point_at,
  get_points,
  get_spaced_points,
  get_tangent,
  get_tangent_at,
  compute_frenet_frames,
  is_catmull_rom_curve3,
  is_closed,
}
