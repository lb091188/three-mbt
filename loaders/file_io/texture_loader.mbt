// three.js TextureLoader.js 迁移(薄糖):new Texture + 委托 ImageLoader
// (共享 manager/path/crossOrigin)——本仓 Texture::from_rgba 在解码出口
// 一步建好像素源与 mip 链(上游 texture.image = image; needsUpdate 的
// 等价物),故 load 即 ImageLoader::load 直通。
// 【裁剪记档】CubeTextureLoader 不做(CubeTexture 数据层在下批 textures
// 基座,规划 §2.7 阶段 2 cube 视图,届时随做随记)。

///| 纹理加载器(three.js TextureLoader:ImageLoader 委托薄糖)
pub(all) struct TextureLoader {
  /// Loader 基座(manager/path/resource_path/cross_origin)
  base : @loaders.Loader
}

///| 构造(three.js new TextureLoader(manager);缺省 default_loading_manager)
pub fn TextureLoader::new(
  manager~ : @loaders.LoadingManager = @loaders.default_loading_manager,
) -> TextureLoader {
  { base: @loaders.Loader::new(manager~) }
}

///| 加载纹理(three.js TextureLoader.load:每次新建共享 manager/path 的
///| ImageLoader 委托;Cache enabled 时重复 load 同路径免读盘)
pub fn TextureLoader::load(self : TextureLoader, url : String) -> @core.Texture raise {
  let image_loader = ImageLoader::new(manager=self.base.manager)
  ignore(image_loader.base.set_path(self.base.path))
  image_loader.load(url)
}

///| 薄糖入口:默认管理器 + Cache 的 load_texture(path)(等价
///| TextureLoader::new().load(path);应用侧一行取纹理)
pub fn load_texture(path : String) -> @core.Texture raise {
  TextureLoader::new().load(path)
}
