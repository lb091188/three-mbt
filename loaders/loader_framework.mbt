// three.js Loader.js 迁移(计划 §2.12 loaders 框架层):加载器可组合
// 基座——manager 持有 + path/resource_path 前缀解析 + cross_origin 承载。
// 【求框架语义不求 API 对齐记档】MoonBit 无类继承,具体加载器以值字段
// 组合本基座(file_io 子包 FileLoader/ImageLoader/TextureLoader 即此形态,
// `base.manager.item_start(...)` 对位上游 `this.manager.itemStart(...)`);
// 抽象方法面 load/loadAsync/parse(JS 动态分派)与 requestHeader/
// withCredentials/abort(HTTP/Fetch 请求语义)不迁,异步扩展按
// moonbitlang/async 后置(阶段 2 消费方需要时记档)。

///| 加载器基座(three.js Loader):具体加载器以 base 字段组合
pub(all) struct Loader {
  /// 加载管理器(默认 default_loading_manager,对照上游 DefaultLoadingManager)
  mut manager : LoadingManager
  /// CORS 标注(浏览器 Image 跨域语义;宿主文件 IO 不消费,仅承载字段,
  /// 默认 "anonymous" 同上游)
  mut cross_origin : String
  /// 资产基路径(load 前拼接:this.path + url;上游默认 '')
  mut path : String
  /// 依赖资源(贴图等)基路径(上游默认 '')
  mut resource_path : String
}

///| 构造(three.js new Loader(manager);缺省用 default_loading_manager)
pub fn Loader::new(
  manager~ : LoadingManager = default_loading_manager,
) -> Loader {
  { manager, cross_origin: "anonymous", path: "", resource_path: "" }
}

///| 置 CORS 标注(three.js setCrossOrigin;返回自身供链式)
pub fn Loader::set_cross_origin(self : Loader, cross_origin : String) -> Loader {
  self.cross_origin = cross_origin
  self
}

///| 置资产基路径(three.js setPath;返回自身供链式)
pub fn Loader::set_path(self : Loader, path : String) -> Loader {
  self.path = path
  self
}

///| 置依赖资源基路径(three.js setResourcePath;返回自身供链式)
pub fn Loader::set_resource_path(
  self : Loader,
  resource_path : String,
) -> Loader {
  self.resource_path = resource_path
  self
}

///| 加载器建默认材质用的材质名(three.js Loader.DEFAULT_MATERIAL_NAME)
pub const LOADER_DEFAULT_MATERIAL_NAME : String = "__DEFAULT"
