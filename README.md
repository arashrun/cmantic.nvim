
  你可以按照以下方式更新你的 lazy.nvim 配置：

  推荐配置示例

```lua
    1 {
    2   "your-github-username/cmantic.nvim", -- 替换为你的仓库路径
    3   dependencies = { "neovim/nvim-lspconfig" },
    4   opts = {}, -- 这会自动调用 require("cmantic").setup({})
    5   keys = {
    6     {
    7       "<leader>ca",
    8       function()
    9         require("cmantic").code_action()
   10       end,
    9       desc = "Cmantic Code Action",
   10       ft = { "c", "cpp", "objc", "objcpp", "cuda" } -- 仅在这些文件类型中生效
   11     },
    12     {
    13       "<leader>ca",
    14       function()
    15         require("cmantic").code_action_visual()
    16       end,
    17       mode = "v",
    18       desc = "Cmantic Code Action Visual",
    16       ft = { "c", "cpp", "objc", "objcpp", "cuda" }
    17     },
   18   },
   19 }

```

  关键点说明：
   1. opts = {}: 这是必须的，它等同于 config = function(_, opts)
      require("cmantic").setup(opts) end。
   2. keys: 只需要一个按键，不同 mode 用不同函数。
       * normal 模式调用 `require("cmantic").code_action()`
       * Visual 模式调用 `require("cmantic").code_action_visual()`
    3. ft: 指定这些快捷键只在 C/C++ 相关的文件中生效，避免污染全局快捷键空间。
   4. 不需要手写 `:'<,'>`，helper 会自动把 Visual 选区转换成 range。

  如果你希望覆盖原生的 code_action 快捷键，可以将原有的 vim.lsp.buf.code_action
  绑定改为调用 CmanticCodeAction，或者在你的 on_attach
  函数里进行逻辑合并。但目前作为独立插件，上面的配置是最干净的做法。
