// three.js LoadingManager.js 迁移(计划 §2.12/§3 阶段 1 loaders 框架层):
// 加载项计数状态机 + onStart/onLoad/onProgress/onError 回调 + URL 改写器,
// 纯逻辑零宿主依赖(wasm 友好)。语义逐条对照上游:
//   item_start:items_total++ 且首个未加载项触发 onStart;置 is_loading
//   item_end:items_loaded++ → onProgress;items_loaded == items_total 时
//     置 is_loading=false 并触发 onLoad(恰一次/一轮)
//   item_error:仅触发 onError,不推进计数(item_end 由加载器在错误路径
//     自行补调,FileLoader/ImageLoader 宿主实现均如此)
// 【求框架语义不求 API 对齐记档】①上游 itemsLoaded/itemsTotal/isLoading
// 为构造器闭包私有,本仓 pub(all) 扁平承载(进度 UI 直读,测试免回调计数);
// ②addHandler/removeHandler/getHandler(JS RegExp 分发到具体 Loader)与
// abort(AbortController)属异步/正则宿主面,不迁;③resolve_url 的 NFC
// Unicode 归一化(浏览器 percent-encode 前置,RFC 3987)不迁,原样传递
// ——本地路径/ASCII URL 语义等价;④上游 url_modifier 为单槽(setURLModifier
// 覆盖),保持同语义(规划文"链"按覆盖口径承载)。

///| 加载管理器:加载项计数状态机 + 生命周期回调(three.js LoadingManager)
pub(all) struct LoadingManager {
  /// 首个加载项启动时触发 (url, items_loaded, items_total)(three.js onStart;
  /// 上游刻意不在构造器置默认,此处 None 即"未设")
  mut on_start : ((String, Int, Int) -> Unit)?
  /// 全部加载项完成时触发(three.js onLoad;每轮 item 追平时恰一次)
  mut on_load : (() -> Unit)?
  /// 单个加载项完成时触发 (url, items_loaded, items_total)(three.js onProgress)
  mut on_progress : ((String, Int, Int) -> Unit)?
  /// 单个加载项出错时触发 (url)(three.js onError;不推进计数)
  mut on_error : ((String) -> Unit)?
  /// URL 改写器(set_url_modifier 覆盖式设置;resolve_url 逐 URL 调用,
  /// 可做 zip 内资产/blob/data URI 重定向)
  mut url_modifier : ((String) -> String)?
  /// 是否有未完成加载项(three.js isLoading)
  mut is_loading : Bool
  /// 已完成项数(three.js itemsLoaded)
  mut items_loaded : Int
  /// 总项数(three.js itemsTotal;item_start 递增)
  mut items_total : Int
}

///| 构造(three.js new LoadingManager(onLoad, onProgress, onError);
///| 回调亦可构造后字段赋值,与上游 this.onLoad = ... 惯用法一致)
pub fn LoadingManager::new(
  on_load~ : (() -> Unit)? = None,
  on_progress~ : ((String, Int, Int) -> Unit)? = None,
  on_error~ : ((String) -> Unit)? = None,
) -> LoadingManager {
  {
    on_start: None,
    on_load,
    on_progress,
    on_error,
    url_modifier: None,
    is_loading: false,
    items_loaded: 0,
    items_total: 0,
  }
}

///| 加载器开始加载一项时上报(three.js itemStart):items_total 递增,
///| 从空闲转忙时触发 on_start(url, items_loaded, items_total)
pub fn LoadingManager::item_start(self : LoadingManager, url : String) -> Unit {
  self.items_total = self.items_total + 1
  if !(self.is_loading) {
    match self.on_start {
      Some(cb) => cb(url, self.items_loaded, self.items_total)
      None => ()
    }
  }
  self.is_loading = true
}

///| 加载器完成一项时上报(three.js itemEnd):items_loaded 递增并触发
///| on_progress;全部追平时转空闲并触发 on_load
pub fn LoadingManager::item_end(self : LoadingManager, url : String) -> Unit {
  self.items_loaded = self.items_loaded + 1
  match self.on_progress {
    Some(cb) => cb(url, self.items_loaded, self.items_total)
    None => ()
  }
  if self.items_loaded == self.items_total {
    self.is_loading = false
    match self.on_load {
      Some(cb) => cb()
      None => ()
    }
  }
}

///| 加载器一项出错时上报(three.js itemError):仅触发 on_error(url),
///| 不推进计数(补 item_end 与否由加载器错误路径决定,上游 FileLoader/
///| ImageLoader 均 item_error 后补 item_end)
pub fn LoadingManager::item_error(self : LoadingManager, url : String) -> Unit {
  match self.on_error {
    Some(cb) => cb(url)
    None => ()
  }
}

///| 解析 URL(three.js resolveURL):经 url_modifier 改写后返回;
///| 未设改写器时原样返回
pub fn LoadingManager::resolve_url(
  self : LoadingManager,
  url : String,
) -> String {
  match self.url_modifier {
    Some(modifier) => modifier(url)
    None => url
  }
}

///| 设置 URL 改写器(three.js setURLModifier,覆盖式;返回自身供链式)
pub fn LoadingManager::set_url_modifier(
  self : LoadingManager,
  transform : (String) -> String,
) -> LoadingManager {
  self.url_modifier = Some(transform)
  self
}

///| 全局默认加载管理器(three.js DefaultLoadingManager 单例;
///| 未显式传 manager 的加载器共用本实例)
pub let default_loading_manager : LoadingManager = LoadingManager::new()
