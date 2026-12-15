return {
  {
    "iamcco/markdown-preview.nvim",
    init = function()
      vim.g.mkdp_combine_preview = 1
      vim.g.mkdp_auto_close = 0
      vim.g.mkdp_refresh_slow = 1
      vim.g.mkdp_preview_options = {
        mkit = vim.empty_dict(),
        katex = vim.empty_dict(),
        uml = vim.empty_dict(),
        maid = vim.empty_dict(),
        disable_sync_scroll = 0,
        sync_scroll_type = "middle",
        hide_yaml_meta = 1,
        sequence_diagrams = vim.empty_dict(),
        flowchart_diagrams = vim.empty_dict(),
        content_editable = false,
        disable_filename = 1,
        toc = vim.empty_dict(),
      }
    end,
  },
}
