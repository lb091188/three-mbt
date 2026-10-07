// extras 包 CatmullRomCurve3 + compute_frenet_frames 测试:三种 curveType
// (centripetal/chordal/catmullrom)逐型锁、closed 折返、tension 参与、
// 弧长表/等距采样;Frenet 标架(tangents/normals/binormals)与 three.cjs
// 同构造 computeFrenetFrames 实跑逐帧对拍(开放/闭合两形态,闭合含首法
// 向乘子扭转语义)。基准值由 node 实跑取 17 位有效数字。

///| 顶点数组逐项对拍(golden 为扁平 [x,y,z,...])
fn vec3s_close(actual : Array[@math3d.Vector3], golden : Array[Double]) -> Bool {
  if actual.length() * 3 != golden.length() {
    return false
  }
  for i in 0..<actual.length() {
    if !(tclose(actual[i].x, golden[i * 3]) &&
      tclose(actual[i].y, golden[i * 3 + 1]) &&
      tclose(actual[i].z, golden[i * 3 + 2])) {
      return false
    }
  }
  true
}

///| 标准对称点列(three.js 文档示例构型)
fn wave5() -> Array[@math3d.Vector3] {
  [
    @math3d.Vector3::new(-10.0, 0.0, 10.0),
    @math3d.Vector3::new(-5.0, 5.0, 5.0),
    @math3d.Vector3::new(0.0, 0.0, 0.0),
    @math3d.Vector3::new(5.0, -5.0, 5.0),
    @math3d.Vector3::new(10.0, 0.0, 10.0),
  ]
}

test "CatmullRomCurve3:对称点列三 curveType 同值(three.cjs 实跑对拍)" {
  // 对称构型下三型数值一致(r186 实跑同值)
  for ty in [@extras.Centripetal, @extras.Chordal, @extras.CatmullRom] {
    let c = @extras.CatmullRomCurve3::new(wave5(), curve_type=ty)
    debug_inspect(v3close(c.get_point(0.0), -10.0, 0.0, 10.0), content="true")
    debug_inspect(
      v3close(c.get_point(0.1), -8.0, 2.4800000000000004, 8.0),
      content="true",
    )
    debug_inspect(v3close(c.get_point(0.5), 0.0, 0.0, 0.0), content="true")
    debug_inspect(
      v3close(c.get_point(0.9), 8.0, -2.4799999999999995, 8.0),
      content="true",
    )
    debug_inspect(v3close(c.get_point(1.0), 10.0, 0.0, 10.0), content="true")
  }
}

test "CatmullRomCurve3:非对称点列三 curveType 分化逐型锁(three.cjs 实跑)" {
  let pts : Array[@math3d.Vector3] = [
    @math3d.Vector3::new(0.0, 0.0, 0.0),
    @math3d.Vector3::new(3.0, 7.0, 1.0),
    @math3d.Vector3::new(6.0, -2.0, 4.0),
    @math3d.Vector3::new(10.0, 5.0, -3.0),
    @math3d.Vector3::new(2.0, 8.0, 8.0),
  ]
  let ts = [0.2, 0.35, 0.6, 0.85]
  let centripetal : Array[Double] = [
    2.4217981471831700, 6.4924472932462347, 0.70206793033370163,
    4.1911488888038404, 3.9575297899596547, 2.5173826156506482,
    8.0277768112589776, -0.19999405356493716, 1.1952758010794735,
    7.7649916510395514, 6.5835109967948062, -0.058401672991379328,
  ]
  let chordal : Array[Double] = [
    2.4381456256299092, 6.3777966062279425, 0.72661644024020000,
    4.2383160705665057, 4.1494095346215847, 2.5024727799414777,
    7.9639007857901802, -0.24584182034533308, 1.3188590418656763,
    7.8774551970707920, 6.6998100366151006, -0.24100484929880706,
  ]
  let catmullrom : Array[Double] = [
    2.4000000000000004, 6.6240000000000014, 0.67200000000000004,
    4.1519999999999992, 3.7840000000000007, 2.5359999999999991,
    8.1039999999999992, -0.16000000000000092, 1.0560000000000014,
    7.6639999999999997, 6.4880000000000004, 0.10399999999999876,
  ]
  let samples = (
    ty : @extras.CurveType,
  ) => {
    let c = @extras.CatmullRomCurve3::new(pts, curve_type=ty)
    let out : Array[@math3d.Vector3] = []
    for t in ts {
      out.push(c.get_point(t))
    }
    out
  }
  debug_inspect(vec3s_close(samples(@extras.Centripetal), centripetal), content="true")
  debug_inspect(vec3s_close(samples(@extras.Chordal), chordal), content="true")
  debug_inspect(vec3s_close(samples(@extras.CatmullRom), catmullrom), content="true")
}

test "CatmullRomCurve3:闭合折返与 tension(three.cjs 实跑对拍)" {
  // closed:首尾相接,intPoint 负值折返路径
  let c = @extras.CatmullRomCurve3::new(wave5(), closed=true)
  debug_inspect(v3close(c.get_point(0.0), -10.0, 0.0, 10.0), content="true")
  debug_inspect(
    v3close(c.get_point(0.25), -3.75, 4.453125, 3.515625),
    content="true",
  )
  debug_inspect(v3close(c.get_point(0.5), 2.5, -3.125, 1.875), content="true")
  debug_inspect(
    v3close(c.get_point(0.75), 9.7635663363883758, -1.2053207518913114, 9.0290542481086895),
    content="true",
  )
  debug_inspect(v3close(c.get_point(1.0), -10.0, 0.0, 10.0), content="true")
  // 非对称点列闭合(实跑)
  let pts : Array[@math3d.Vector3] = [
    @math3d.Vector3::new(0.0, 0.0, 0.0),
    @math3d.Vector3::new(3.0, 7.0, 1.0),
    @math3d.Vector3::new(6.0, -2.0, 4.0),
    @math3d.Vector3::new(10.0, 5.0, -3.0),
    @math3d.Vector3::new(2.0, 8.0, 8.0),
  ]
  let cc = @extras.CatmullRomCurve3::new(pts, closed=true)
  let got : Array[@math3d.Vector3] = []
  for t in [0.1, 0.3, 0.55, 0.8] {
    got.push(cc.get_point(t))
  }
  debug_inspect(
    vec3s_close(got, [
      1.2606437417226575, 3.6101066784352622, -0.019680471157273893,
      4.4746877523193849, 2.6614758925200981, 2.9752008064122144,
      9.7011135963462358, 3.1477791654908325, -2.1006875798687448,
      2.0, 8.0, 8.0,
    ]),
    content="true",
  )
  // catmullrom 型 tension=0.1 参与端斜率
  let ct = @extras.CatmullRomCurve3::new(
    wave5(),
    curve_type=@extras.CatmullRom,
    tension=0.1,
  )
  debug_inspect(
    v3close(ct.get_point(0.3), -4.3840000000000003, 4.5120000000000005, 4.3520000000000003),
    content="true",
  )
  debug_inspect(
    v3close(ct.get_point(0.6), 1.8079999999999994, -1.9039999999999995, 1.6639999999999993),
    content="true",
  )
}

test "CatmullRomCurve3:弧长表/等距采样/等距切向(three.cjs 实跑对拍)" {
  let c = @extras.CatmullRomCurve3::new(wave5())
  let lens = c.get_lengths(200)
  debug_inspect(lens.length(), content="201")
  debug_inspect(lens[0], content="0")
  debug_inspect(tclose(lens[1], 0.17434403230394740), content="true")
  debug_inspect(tclose(lens[100], 17.791746527419754), content="true")
  debug_inspect(tclose(lens[200], 35.583493054839501), content="true")
  debug_inspect(tclose(c.get_length(), 35.583493054839501), content="true")
  // getPointAt(0.5):对称构型落在中点(实跑 ~1e-15 级零向量)
  debug_inspect(v3close(c.get_point_at(0.5), 0.0, 0.0, 0.0), content="true")
  // getTangentAt(0.3)
  debug_inspect(
    v3close(c.get_tangent_at(0.3), 0.55199457805171315, -0.42255032717745866, -0.71885548394912735),
    content="true",
  )
}

test "computeFrenetFrames:开放曲线 8 段逐帧对拍(tangents/normals/binormals)" {
  let c = @extras.CatmullRomCurve3::new(wave5())
  let fr = c.compute_frenet_frames(8, false)
  debug_inspect(fr.tangents.length(), content="9")
  debug_inspect(fr.normals.length(), content="9")
  debug_inspect(fr.binormals.length(), content="9")
  debug_inspect(
    vec3s_close(fr.tangents, [
      0.57727331994854558, 0.57750413691260094, -0.57727331994854558,
      0.52492723716572176, 0.67000208310357079, -0.52492723716572176,
      0.69823562401632355, -0.033967839053083135, -0.71506167514739538,
      0.49238047986663508, -0.61757423096652786, -0.61332172005596208,
      0.70696543053253980, -0.70724810359020451, -4.1421336284766199e-15,
      0.49238047986661021, -0.61757423096655129, 0.61332172005595842,
      0.69823562401640460, -0.033967839052932033, 0.71506167514732333,
      0.52492723716572176, 0.67000208310357079, 0.52492723716572176,
      0.57727331994843889, 0.57750413691281444, 0.57727331994843889,
    ]),
    content="true",
  )
  debug_inspect(
    vec3s_close(fr.normals, [
      -0.40811228117241738, -0.40827546078678500, -0.81655098681930693,
      -0.37540278265764465, -0.37125379300826078, -0.84926048533407972,
      -0.62995428962039424, -0.50361840318494999, -0.59120732147217647,
      -0.86991111281227074, -0.37230658505323966, -0.32348487218371025,
      -0.63359713543553764, -0.63334389921094647, -0.44433115499608533,
      -0.50367433251800720, -0.77685931839145295, -0.37789120946498206,
      -0.11050093542015214, -0.99201599919416661, 0.060776645301221066,
      0.38097452224218342, -0.73645295758775453, 0.55901292888679144,
      0.31608897123631191, -0.80989252169117865, 0.49412737788092004,
    ]),
    content="true",
  )
  debug_inspect(
    vec3s_close(fr.binormals, [
      -0.70724810359012602, 0.70696543053261807, 0.0,
      -0.76388752212250399, 0.64285910572523974, 0.056639418532377889,
      -0.34003618387371543, 0.86325818263339094, -0.37304249593457284,
      -0.028567793964853871, 0.69281301660123040, -0.72055118151029685,
      0.31425236673702395, 0.31412676629083075, -0.89586261485779417,
      0.70984056647170157, -0.12284815291423934, -0.69356665254083061,
      0.70728817085095752, -0.12145140284440195, -0.69641438822114621,
      0.76112404316504301, -0.093457208909341394, -0.64183793984071502,
      0.75288994968619249, -0.10277682208206315, -0.65007203321956542,
    ]),
    content="true",
  )
}

test "computeFrenetFrames:闭合曲线首尾法向对齐(含扭转乘子)" {
  let c = @extras.CatmullRomCurve3::new(wave5(), closed=true)
  let fr = c.compute_frenet_frames(8, true)
  debug_inspect(
    vec3s_close(fr.tangents, [
      -0.45812820168235507, 0.62879748126974599, -0.62827723050586104,
      0.70964701812095421, 0.43525804671253543, -0.55403207708942859,
      0.49504466621817705, -0.64273451519086400, -0.58465641314476191,
      0.50585608305598018, -0.67252012988052690, 0.54020949467844459,
      0.72683551491942811, 0.34767285068056247, 0.59231218386207551,
      0.18545023792147219, 0.77124330974194832, 0.60892689744595307,
      -0.99662156801666979, -0.066136873383043943, 0.048696654331788679,
      -0.99670904292014728, -0.071407415092066315, -0.038367497065527882,
      -0.46275550371673696, 0.62652657306298409, -0.62715372678939119,
    ]),
    content="true",
  )
  debug_inspect(
    vec3s_close(fr.normals, [
      -0.88888612927826216, -0.32407959785625584, 0.32381146278357115,
      -0.69574529463333767, 0.30893879816761377, -0.64845609256318992,
      -0.66597018214431891, 0.15149046021316331, -0.73043436184168276,
      -0.21021708478956813, -0.70347277514832940, -0.67892181573998867,
      0.36918821663092050, -0.92499498492367249, 0.089912949940124609,
      0.53438241775838480, -0.59918851235640735, 0.59616152027015157,
      0.069396092779321086, -0.36098532662289967, 0.92998590111351787,
      0.0051271108953013650, -0.52789407464259341, 0.84929474194245802,
      -0.88648587404904067, -0.32735121273044926, 0.32708405438879429,
    ]),
    content="true",
  )
  debug_inspect(
    vec3s_close(fr.binormals, [
      2.7755575615628914e-17, 0.70681407866719159, 0.70739936259361236,
      -0.11108372818558229, 0.84564014318073777, 0.52206623485306247,
      0.55804524453093940, 0.75096137280606423, -0.35304747784063673,
      0.83661126008310238, 0.22987546526453626, -0.49723120373884028,
      0.57914609120038996, 0.15332275358115030, -0.80067592587863134,
      0.82464758584838660, 0.21484153192155425, -0.52325851671618995,
      -0.043927582120557571, 0.93022336454320109, 0.36435540285134788,
      -0.080899916533153704, 0.84630303498635062, 0.52652291163615994,
      -0.00037268133317006069, 0.70732286600240579, 0.70689053207605335,
    ]),
    content="true",
  )
  // 闭合后处理:首/末法向夹角被均摊,首末近似同向(实跑差异 ~1e-3 级
  // 离散扭转,此处锁点积为正且接近 1)
  let d = fr.normals[0].dot(fr.normals[8])
  debug_inspect(d > 0.999, content="true")
}

test "computeFrenetFrames:单位性(标架正交,T×N=B)" {
  let c = @extras.CatmullRomCurve3::new(wave5())
  let fr = c.compute_frenet_frames(8, false)
  let mut unit_ok = true
  let mut cross_ok = true
  for i in 0..=8 {
    if !(tclose(fr.tangents[i].length(), 1.0) &&
      tclose(fr.normals[i].length(), 1.0) &&
      tclose(fr.binormals[i].length(), 1.0)) {
      unit_ok = false
    }
    let b = fr.tangents[i].cross(fr.normals[i])
    if !(tclose(b.x, fr.binormals[i].x) &&
      tclose(b.y, fr.binormals[i].y) &&
      tclose(b.z, fr.binormals[i].z)) {
      cross_ok = false
    }
  }
  debug_inspect(unit_ok, content="true")
  debug_inspect(cross_ok, content="true")
}
