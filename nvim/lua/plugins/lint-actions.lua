return {
  "geodimm/lint-actions.nvim",
  -- Pinned to the v0.8.2 release; the exact commit is recorded in lazy-lock.json.
  tag = "v0.8.2",
  main = "lint_actions",
  event = "VeryLazy",
  -- Core only: the bundled integrations need nvim-lint, which isn't installed.
  opts = {},
}
