// three.js Clock/Timer 迁移(计划 §2.2 core 缺口"Clock/Timer 全库无时间
// 基元")。两个类型同文件:
//   Clock —— three.js Clock 全公开面直译(r183 起标记 deprecated,仍迁:
//   存量 API 面与游戏/动画主循环的时间口径);时间源为可注入函数字段,
//   测试注入确定性毫秒序列与 three.cjs 实跑对拍(three.cjs 侧 patch
//   performance.now 同步注入),避免墙钟不可测。
//   Timer —— three.js Timer(r183 起的 Clock 替代设计)的纯函数语义面:
//   update(timestamp) 显式推进、getDelta/getElapsed 一帧内多次查询同值。
// 【裁剪记档】①Timer.connect/disconnect 的 Page Visibility API 绑定属
//   宿主 DOM 语义,不迁(three.js 该路径为浏览器避免大跳变,本仓宿主
//   由调用方主循环自行处理);②setInterval/requestAnimationFrame 等
//   宿主 tick 不迁 —— 只搬 update 时机与 interval(timescale)语义,
//   tick 由调用方每步调 update 承担。
// 【时间源取舍记档】three.js Clock 用 performance.now()(毫秒,单调),
// native/wasm 无该 API,默认取 @env.now()(Unix 纪元毫秒,墙钟)——
// 同为毫秒 Double 口径;墙钟跳变(NTP 校时)three.js 的 Clock 同样不防
// (performance.now 亦非绝对单调),口径等价。

///| 时钟(three.js Clock)
pub(all) struct Clock {
  /// 首次 getDelta 是否自动 start(three.js autoStart,默认 true)
  mut auto_start : Bool
  /// start() 上次被调用的时刻(毫秒;three.js startTime)
  mut start_time : Double
  /// start()/getElapsedTime()/getDelta() 上次被调用的时刻(毫秒;
  /// three.js oldTime)
  mut old_time : Double
  /// 累计运行时间(秒;three.js elapsedTime)
  mut elapsed_time : Double
  /// 是否运行中(three.js running)
  mut running : Bool
  /// 时间源(毫秒;默认 @env.now() 墙钟。对拍测试经
  /// with_time_source 注入确定性序列)
  now : () -> Double
}

///| 构造(three.js new Clock(autoStart=true);autoStart=false 时首次
///| getDelta 不自动启动、返 0,须显式 start)
pub fn Clock::new(auto_start~ : Bool = true) -> Clock {
  {
    auto_start,
    start_time: 0.0,
    old_time: 0.0,
    elapsed_time: 0.0,
    running: false,
    now: fn() { @env.now().to_double() },
  }
}

///| 构造并指定时间源(毫秒;对拍测试注入确定性时间序列用)
pub fn Clock::with_time_source(auto_start : Bool, now : () -> Double) -> Clock {
  {
    auto_start,
    start_time: 0.0,
    old_time: 0.0,
    elapsed_time: 0.0,
    running: false,
    now,
  }
}

///| 开始计时(three.js start:startTime/oldTime 取当前时刻、
///| elapsedTime 归零、running=true)
pub fn Clock::start(self : Clock) -> Unit {
  self.start_time = (self.now)()
  self.old_time = self.start_time
  self.elapsed_time = 0.0
  self.running = true
}

///| 停止计时(three.js stop:先 getElapsedTime 收尾累计,再 running=false
///| 且 autoStart 置 false —— 停止后 getDelta 不再自启,恒返 0)
pub fn Clock::stop(self : Clock) -> Unit {
  ignore(self.get_elapsed_time())
  self.running = false
  self.auto_start = false
}

///| 累计时间(秒;three.js getElapsedTime:先 getDelta 推进累计再返回)
pub fn Clock::get_elapsed_time(self : Clock) -> Double {
  ignore(self.get_delta())
  self.elapsed_time
}

///| 帧步长(秒;three.js getDelta:autoStart 且未运行时先 start 并返 0;
///| 运行中按 (now()-oldTime)/1000 推进累计;未启动且 autoStart=false
///| 时返 0 不推进)
pub fn Clock::get_delta(self : Clock) -> Double {
  if self.auto_start && !self.running {
    self.start()
    return 0.0
  }
  if self.running {
    let new_time = (self.now)()
    let diff = (new_time - self.old_time) / 1000.0
    self.old_time = new_time
    self.elapsed_time = self.elapsed_time + diff
    diff
  } else {
    0.0
  }
}

///| 计时器(three.js Timer:update 显式推进 + 查询分离的设计)
pub(all) struct Timer {
  /// 上一次 update 的时刻(相对 startTime 的毫秒;three.js _previousTime)
  mut previous_time : Double
  /// 最近一次 update 的时刻(相对 startTime 的毫秒;three.js _currentTime)
  mut current_time : Double
  /// 构造时刻(毫秒绝对值;three.js _startTime)
  start_time : Double
  /// 最近一步的步长(毫秒,已乘 timescale;three.js _delta)
  mut delta : Double
  /// 累计步长(毫秒;three.js _elapsed)
  mut elapsed : Double
  /// 时间缩放(three.js _timescale,默认 1;update 时乘进步长)
  mut timescale : Double
  /// 时间源(毫秒;默认 @env.now() 墙钟,timestamp 省略时取用)
  now : () -> Double
}

///| 构造(startTime 取当前时刻;three.js new Timer())
pub fn Timer::new() -> Timer {
  let now = fn() { @env.now().to_double() }
  let start = now()
  {
    previous_time: 0.0,
    current_time: 0.0,
    start_time: start,
    delta: 0.0,
    elapsed: 0.0,
    timescale: 1.0,
    now,
  }
}

///| 构造并指定时间源(毫秒;startTime 取该源的首次调用值)
pub fn Timer::with_time_source(now : () -> Double) -> Timer {
  let start = now()
  {
    previous_time: 0.0,
    current_time: 0.0,
    start_time: start,
    delta: 0.0,
    elapsed: 0.0,
    timescale: 1.0,
    now,
  }
}

///| 推进内部状态(three.js update:previousTime=currentTime;
///| currentTime=timestamp-startTime;delta=(currentTime-previousTime)*
///| timescale;elapsed+=delta)。timestamp 为毫秒绝对值,省略时取内部
///| 时间源;每模拟步调一次,之后 getDelta/getElapsed 可多次查询同值
pub fn Timer::update(self : Timer, timestamp? : Double) -> Timer {
  let t = match timestamp {
    Some(ts) => ts
    None => (self.now)()
  }
  self.previous_time = self.current_time
  self.current_time = t - self.start_time
  self.delta = (self.current_time - self.previous_time) * self.timescale
  self.elapsed = self.elapsed + self.delta
  self
}

///| 最近一步长(秒;three.js getDelta = _delta/1000)
pub fn Timer::get_delta(self : Timer) -> Double {
  self.delta / 1000.0
}

///| 累计时间(秒;three.js getElapsed = _elapsed/1000)
pub fn Timer::get_elapsed(self : Timer) -> Double {
  self.elapsed / 1000.0
}

///| 取时间缩放(three.js getTimescale)
pub fn Timer::get_timescale(self : Timer) -> Double {
  self.timescale
}

///| 设时间缩放(three.js setTimescale:后续 update 的步长按该系数缩放)
pub fn Timer::set_timescale(self : Timer, timescale : Double) -> Timer {
  self.timescale = timescale
  self
}

///| 重置当前时刻到 now(three.js reset:_currentTime = now - _startTime;
///| 不归零 elapsed/delta —— 调用方在可见性恢复等场景避免大跳变)
pub fn Timer::reset(self : Timer) -> Timer {
  self.current_time = (self.now)() - self.start_time
  self
}
