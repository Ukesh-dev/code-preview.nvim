local M = {}
local platform = require("code-preview.platform")
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":h:h:h:h")
local script = root .. "/bin/hook-entry" .. platform.script_ext()
local key = "code-preview.nvim"

local function hooks_path()
  local cwd = vim.fn.getcwd()
  return (vim.fs.root(cwd, ".git") or cwd) .. "/.agents/hooks.json"
end

local function read(path)
  if not vim.uv.fs_lstat(path) then return vim.empty_dict() end
  local data = vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
  assert(type(data) == "table" and not vim.islist(data), "Expected an object in " .. path)
  return data
end

local function update(install)
  local path = hooks_path()
  local dir = vim.fs.dirname(path)
  for _, p in ipairs({ dir, path }) do
    local stat = vim.uv.fs_lstat(p)
    assert(not stat or stat.type ~= "link", "Refusing to edit a symlink: " .. p)
  end
  local data = read(path)
  if install then
    assert(vim.fn.filereadable(script) == 1, "Missing " .. script)
    platform.make_executable(script)
    local function group(phase)
      local cmd = platform.hook_command(script, "antigravity " .. phase)
      return { { matcher = "^(edit_file|write_file)$", hooks = { { type = "command", command = cmd } } } }
    end
    data[key] = { PreToolUse = group("pre"), PostToolUse = group("post") }
    vim.fn.mkdir(dir, "p")
  elseif data[key] then
    data[key] = nil
  else
    return
  end
  if not next(data) then data = vim.empty_dict() end
  assert(vim.fn.writefile({ vim.json.encode(data) }, path) == 0, "Failed to update " .. path)
  vim.notify("Updated " .. path)
end

function M.install() update(true) end
function M.uninstall() update(false) end

function M.install_state()
  local ok, data = pcall(read, hooks_path())
  return { state = ok and data[key] and "installed" or "missing" }
end

return M
