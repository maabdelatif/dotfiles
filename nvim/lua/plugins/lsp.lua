return {
  {
    "neovim/nvim-lspconfig",
    config = function()
      -- gopls only starts in workspaces you have trusted (:LspTrust); see config/lsp_trust.lua
      require("config.lsp_trust").gate("gopls")
      vim.lsp.enable("gopls")

      -- Built-in LSP completion (Neovim 0.11+), no completion plugin needed.
      -- Opens as you type; <C-y> accepts, <C-n>/<C-p> move, <C-Space> opens it by hand.
      vim.opt.completeopt = { "menuone", "noselect", "popup", "fuzzy" }
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("user.lsp", { clear = true }),
        callback = function(ev)
          local client = vim.lsp.get_client_by_id(ev.data.client_id)
          if client and client:supports_method("textDocument/completion") then
            vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
            vim.keymap.set("i", "<C-Space>", vim.lsp.completion.get, { buffer = ev.buf, desc = "LSP: Complete" })
          end
          -- Neovim 0.11 already maps grn (rename), gra (code action), grr (references),
          -- gri (implementation), gO (symbols) and K (hover). Add the usual jumps.
          vim.keymap.set("n", "gd", vim.lsp.buf.definition, { buffer = ev.buf, desc = "LSP: Go to definition" })
          vim.keymap.set("n", "gD", vim.lsp.buf.declaration, { buffer = ev.buf, desc = "LSP: Go to declaration" })
        end,
      })
    end,
  },
}
