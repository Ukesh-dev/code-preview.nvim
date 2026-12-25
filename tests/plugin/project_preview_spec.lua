local rpc = require("code-preview.rpc")
local cfg = require("code-preview").config
local normalise = require("code-preview.pre_tool.normalisers").normalise

describe("project socket filter", function()
  local previous
  before_each(function()
    previous = cfg.socket
    cfg.socket = { match_project_only = true }
  end)
  after_each(function() cfg.socket = previous end)

  it("checks directory boundaries and rejects missing cwd", function()
    local cwd = vim.fn.getcwd()
    assert.equals("yes", rpc.accepts_cwd(cwd))
    assert.equals("yes", rpc.accepts_cwd(cwd .. "/lua"))
    assert.equals("no", rpc.accepts_cwd(cwd .. "-other"))
    assert.equals("no", rpc.accepts_cwd(""))
    cfg.socket.match_project_only = false
    assert.equals("yes", rpc.accepts_cwd(cwd .. "-other"))
  end)
end)

describe("Antigravity", function()
  it("maps an edit with an empty replacement", function()
    local input = normalise({
      cwd = "/project",
      toolCall = { name = "edit_file", args = { Path = "test.lua", Target = "old", Replacement = "" } },
    }, "antigravity")
    assert.equals("Edit", input.tool_name)
    assert.equals("/project/test.lua", input.tool_input.file_path)
    assert.equals("", input.tool_input.new_string)
  end)

  it("previews appends without modifying the original", function()
    local path = vim.fn.tempname()
    vim.fn.writefile({ "original" }, path)
    local diff = require("code-preview.diff")
    local original = diff.show_diff
    local proposed
    diff.show_diff = function(_, file) proposed = vim.fn.readfile(file) end
    local response = require("code-preview.pre_tool").handle({
      cwd = vim.fn.getcwd(),
      toolCall = { name = "write_file", args = { Path = path, Content = "new", Append = true } },
    }, "antigravity")
    diff.show_diff = original
    assert.same({ "original" }, vim.fn.readfile(path))
    vim.fn.delete(path)
    assert.same({ "original", "new" }, proposed)
    assert.equals("force_ask", vim.json.decode(response).decision)
  end)
end)
