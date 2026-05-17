需要实现一个nvim的插件,针对c/c++类型文件的开发.在实际采用nvim+clangd的组合过程中,clangd没有提供诸如指定头文件中的方法声明在对应源文件中添加定义等code action功能.该插件的目标在于弥补clangd的功能缺失

## mvp版本

- [ ] 需要兼容c++方法和c语言函数
- [ ] 头文件中的函数或方法如果没有在clangd定位到的对应源文件中找到definition,
- [ ] 如果未找到对应的源文件则提供code action:在当前文件中添加定义
- [ ] 如果clangd找到了对应的源文件,但是没有找到对应的函数或方法定义.则提供code action:在 `xxx.{c,cpp}` 中添加定义,当执行该action后在对应源文件中头文件中当前函数的上一个函数的实现下方插入一个空的带return的实现
- [ ] 源文件的查找我记得clangd的lsp协议有 `TextDocument/switchSourceHeader` 这个可以请求.这个查询不到的时候才fallback到一些常规源文件匹配手段


## v1.0

- [ ] 可视模式下头文件中选中多个函数声明,能批量判别和执行添加definition操作

