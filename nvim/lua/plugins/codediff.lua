return {
  {
    "esmuellert/codediff.nvim",
    cmd = "CodeDiff",
    keys = {
      { "<leader>gd", "<cmd>CodeDiff<cr>", desc = "CodeDiff: Open Workspace Diff" },
      { "<leader>gh", "<cmd>CodeDiff history<cr>", desc = "CodeDiff: Commit History" },
    },
    opts = {},
  },
}

