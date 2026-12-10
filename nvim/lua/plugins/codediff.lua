return {
  {
    "esmuellert/codediff.nvim",
    cmd = "CodeDiff",
    -- Auto-download is disabled in init.lua; compile the diff library from source instead.
    build = "./build.sh",
    keys = {
      { "<leader>gd", "<cmd>CodeDiff<cr>", desc = "CodeDiff: Open Workspace Diff" },
      { "<leader>gh", "<cmd>CodeDiff history<cr>", desc = "CodeDiff: Commit History" },
    },
    opts = {},
  },
}

