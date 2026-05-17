# cmantic.nvim

`cmantic.nvim` 是一个面向 C / C++ 的 Neovim 插件，用来弥补 `clangd` 在“为头文件里的函数或方法生成定义”这一场景上的不足。

它的目标很直接：

- 在头文件中定位函数或方法声明
- 判断这些声明是否已经有对应定义
- 将缺失的定义插入到对应的源文件中
- 在 Visual 模式下支持一次选中多个声明并批量生成

## 为什么需要它

在实际使用 `nvim + clangd` 的过程中，`clangd` 很擅长补全、跳转和诊断，但对于“从头文件声明直接补定义”这一类操作，体验并不完整。

这个插件并不替代 `clangd`，而是建立在它之上：

- `Tree-sitter` 负责解析头文件中的声明结构
- `clangd` 负责判断定义是否存在，以及查找对应的源文件
- 插件负责把这些能力串起来，生成并插入定义

## 功能

- 支持 C 语言函数和 C++ 成员方法
- 支持从头文件生成定义到对应的 `.c` / `.cpp` 源文件
- 找不到对应源文件时，回退到当前文件
- 支持 Visual 模式一次选中多个声明并批量生成
- 只暴露一个主入口：`CmanticCodeAction`

## 安装

推荐使用 `lazy.nvim`：

```lua
{
  dir = "/home/ccls/github/cmantic.nvim",
  name = "cmantic",
  ft = { "c", "cpp", "h", "hpp" },
  dependencies = { "neovim/nvim-lspconfig" },
  opts = {},
  config = function()
    require("cmantic").setup()
  end,
}
```

### 依赖

你还需要：

- Neovim `0.10+`
- 已启用 `clangd`
- 已安装对应文件类型的 Tree-sitter 解析器

如果你用的是 `nvim-treesitter`，通常需要确保 `c` 和 `cpp` parser 可用。

## 配置

插件本身没有太多参数，默认即可：

```lua
require("cmantic").setup()
```

如果你想自定义日志级别，可以传入配置：

```lua
require("cmantic").setup({
  log_level = "info",
})
```

## 推荐键位

建议把同一个按键在不同模式下绑定到不同 helper：

```lua
{
  "<leader>ca",
  function()
    require("cmantic").code_action()
  end,
  mode = "n",
  desc = "Cmantic Code Action",
  ft = { "c", "cpp", "objc", "objcpp", "cuda" },
},
{
  "<leader>ca",
  function()
    require("cmantic").code_action_visual()
  end,
  mode = "v",
  desc = "Cmantic Code Action Visual",
  ft = { "c", "cpp", "objc", "objcpp", "cuda" },
},
```

这样你不需要手写 `:'<,'>`，Visual 模式会自动读取当前选区。

## 使用方式

### 普通模式

在头文件中把光标放到某个函数或方法声明上，按你绑定的 `code_action` 键位。

插件会：

1. 检查当前位置是否有可用的 cmantic 动作
2. 如果没有定义，就提供“Add Definition”
3. 执行后，把定义插入到对应源文件中

### Visual 模式

在头文件里选中多行函数声明，然后触发 Visual 模式下绑定的 `code_action_visual`。

插件会：

1. 扫描当前选区内的函数 / 方法声明
2. 过滤掉已经有定义的项
3. 批量生成缺失定义
4. 按顺序插入到目标文件中

## 目标文件查找

插件会优先使用 `clangd` 的 `textDocument/switchSourceHeader` 查询对应源文件。

如果找不到对应文件，会退回到当前文件，避免因为找不到源文件而完全无法工作。

## 已知限制

- 复杂宏、条件编译、非常规 C++ 语法下，Tree-sitter 的识别可能不完全准确
- 当前实现主要面向常规的 `.h` / `.hpp` 头文件与对应 `.c` / `.cpp` 源文件
- 批量模式依赖选区范围和解析结果，选区内不是函数声明的内容会被忽略

## 工作原理

简化来说，cmantic.nvim 做了三件事：

1. 用 Tree-sitter 找到头文件里的函数声明
2. 用 `clangd` 判断这些声明是否已有定义
3. 生成定义文本并插入到对应源文件

这也是为什么它能作为一个轻量的 Neovim 插件存在，而不需要修改 `clangd` 本身。

## 开发说明

如果你在仓库里继续开发，建议先运行：

- `git status`
- `git diff --check`

再确认 `pulse/` 测试工程里的行为是否符合预期。
