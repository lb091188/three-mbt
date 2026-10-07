// three.js ImageLoader.js 宿主重实现(计划 §2.12 传输层按宿主语义):
// HTML Image API 换本地文件字节 → loaders 包既有解码(mizchi/image
// JPEG/PNG/BMP → RGBA8 紧排)→ Texture::from_rgba(CPU mip 链)。
// "Image" 在本仓即解码后的 Texture(像素与 mip 链一体),故 load 返回
// Texture;色彩空间 SRGB 出口与 gltf.mbt 贴图路径同语义。
// 【裁剪记档】①HTMLImage 的 complete/naturalWidth 渐进状态机与
// crossOrigin 消费、createElementNS 不迁(无浏览器宿主);②上游缓存
// 解码后的 Image 对象,本仓全局 Cache 收窄为 Bytes(框架层口径),
// 故此处缓存原始图像字节(键 "image:${url}",重复 load 免读盘、
// 重解码——解码为毫秒级纯 CPU,消费方需要"解码级缓存"时自持 Texture
// 或待 Cache 泛型化);③上游"读前先 Cache.add 占位、失败 Cache.remove"
// 的异步占位序列,同步语义下改为成功才入缓存(FileLoader 同口径)。

///| 图像加载器(three.js ImageLoader 的本地文件同步形态):
///| 读字节 → 解码 → Texture(mip 链 + SRGB)
pub(all) struct ImageLoader {
  /// Loader 基座(manager/path/resource_path/cross_origin)
  base : @loaders.Loader
}

///| 构造(three.js new ImageLoader(manager);缺省 default_loading_manager)
pub fn ImageLoader::new(
  manager~ : @loaders.LoadingManager = @loaders.default_loading_manager,
) -> ImageLoader {
  { base: @loaders.Loader::new(manager~) }
}

///| 加载图像(同步语义):path 前缀解析 → manager 改写 → Cache(字节级,
///| 键 "image:${url}")→ 读盘 → 解码建 Texture;读盘/解码失败 raise 且
///| manager 走 item_error + item_end(上游 onImageError 同序列)
pub fn ImageLoader::load(self : ImageLoader, url : String) -> @core.Texture raise {
  let url = self.base.manager.resolve_url(self.base.path + url)
  let bytes = match @loaders.cache_get("image:" + url) {
    Some(cached) => {
      // 命中:仍上报一轮 item(上游异步回调立即化)
      self.base.manager.item_start(url)
      self.base.manager.item_end(url)
      cached
    }
    None => {
      self.base.manager.item_start(url)
      // 失败序列 = item_error + item_end(上游 .catch(itemError)+.finally(itemEnd))
      errdefer {
        self.base.manager.item_error(url)
        self.base.manager.item_end(url)
      }
      let bytes = read_bytes(url)
      @loaders.cache_add("image:" + url, bytes)
      self.base.manager.item_end(url)
      bytes
    }
  }
  // 解码失败与读失败同序列(上游 onImageError → itemError + itemEnd;
  // 字节已入缓存,坏文件重试仍会失败在解码而非读盘)
  errdefer {
    self.base.manager.item_error(url)
    self.base.manager.item_end(url)
  }
  @loaders.load_texture_image_bytes(bytes)
}

///| 读文件字节并解码为 Texture(纯函数底座:不走 manager/Cache;
///| "Bytes→Texture"口径,与 loaders 包 load_texture_image_bytes 组合)
pub fn load_image(path : String) -> @core.Texture raise {
  @loaders.load_texture_image_bytes(read_bytes(path))
}
