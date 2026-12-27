--- Voice input: `:Voice` starts recording from the default mic, `:Voice` again stops and inserts
--- the transcription where recording started. `:Voice!` cancels. Works in any buffer.
---
--- Requires `pw-record` (PipeWire) and `websocat` on $PATH

local Recorder = require('tuque.voice.recorder')
local Connection = require('tuque.voice.connection')

local M = {}

local sample_rate = 16000
--- send audio every 100ms
local chunk_bytes = sample_rate * 2 / 10
--- Turnstile (demo) sessions expire after 60 seconds
local max_duration_ms = 55 * 1000
--- how much text around the cursor to send as context
local context_bytes = 2000

local namespace = vim.api.nvim_create_namespace('tuque.voice')

--- @class tuque.voice.Session
--- @field bufnr integer
--- @field extmark_id integer
--- @field connection tuque.voice.Connection
--- @field recorder tuque.voice.Recorder
--- @field timer uv.uv_timer_t

--- @type tuque.voice.Session?
local session

local prose_filetypes = { '', 'text', 'markdown', 'gitcommit', 'mail', 'org', 'norg', 'rst', 'asciidoc', 'tex' }

--- Insertion point (0-indexed row, byte col): before the cursor in insert mode, after it otherwise
--- @return integer row, integer col
local function insertion_point()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local mode = vim.api.nvim_get_mode().mode
  if mode:sub(1, 1) ~= 'i' and mode:sub(1, 1) ~= 'R' and #line > 0 then
    col = col + #vim.fn.strcharpart(line:sub(col + 1), 0, 1)
  end
  return row - 1, col
end

--- @param bufnr integer
--- @param row integer
--- @param col integer
--- @return tuque.voice.Context
local function build_context(bufnr, row, col)
  local before = table.concat(vim.api.nvim_buf_get_text(bufnr, 0, 0, row, col, {}), '\n')
  local after = table.concat(vim.api.nvim_buf_get_text(bufnr, row, col, -1, -1, {}), '\n')
  local filetype = vim.bo[bufnr].filetype
  local title = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ':t')
  if title == '' then title = '[No Name]' end
  local field_type = 'Code'
  if vim.list_contains(prose_filetypes, filetype) then field_type = 'Document' end

  return {
    app_name = 'Neovim',
    page_title = title,
    field_type = field_type,
    visible_text = { { element_type = 'Other', text = before:sub(-context_bytes) .. after:sub(1, context_bytes) } },
    before_cursor = before:sub(-context_bytes),
    after_cursor = after:sub(1, context_bytes),
  }
end

--- @param bufnr integer
--- @param extmark_id integer
--- @param text string
local function insert(bufnr, extmark_id, text)
  if not vim.api.nvim_buf_is_valid(bufnr) then return end
  local position = vim.api.nvim_buf_get_extmark_by_id(bufnr, namespace, extmark_id, {})
  vim.api.nvim_buf_del_extmark(bufnr, namespace, extmark_id)
  if text == '' or #position == 0 then return end
  local row, col = position[1], position[2]

  -- separate from the preceding word
  local char_before = vim.api.nvim_buf_get_text(bufnr, row, math.max(col - 1, 0), row, col, {})[1]
  if char_before:match('[^%s%(%[{"\'`]') ~= nil and text:match('^[%s%.,;:!?]') == nil then text = ' ' .. text end

  local lines = vim.split(text, '\n', { plain = true })
  vim.api.nvim_buf_set_text(bufnr, row, col, row, col, lines)

  -- move the cursor past the inserted text
  if vim.api.nvim_get_current_buf() == bufnr then
    local end_row = row + #lines - 1
    local end_col = #lines[#lines] + (#lines == 1 and col or 0)
    if vim.api.nvim_get_mode().mode:sub(1, 1) ~= 'i' then end_col = math.max(end_col - 1, 0) end
    vim.api.nvim_win_set_cursor(0, { end_row + 1, end_col })
  end
end

--- @param target tuque.voice.Session
local function finish(target)
  if session == target then session = nil end
  target.timer:stop()
  target.timer:close()
  target.recorder:stop()
  target.connection:close()
end

function M.start()
  if session ~= nil then return end
  for _, executable in ipairs({ 'pw-record', 'websocat' }) do
    if vim.fn.executable(executable) == 0 then
      return vim.notify('voice: `' .. executable .. '` not found on $PATH', vim.log.levels.ERROR)
    end
  end

  local bufnr = vim.api.nvim_get_current_buf()
  local row, col = insertion_point()
  local extmark_id = vim.api.nvim_buf_set_extmark(bufnr, namespace, row, col, {})

  --- @type tuque.voice.Session
  local current = { bufnr = bufnr, extmark_id = extmark_id } ---@diagnostic disable-line: missing-fields
  session = current

  current.connection = Connection.open({
    sample_rate = sample_rate,
    context = build_context(bufnr, row, col),
    on_final = vim.schedule_wrap(function(text)
      finish(current)
      insert(bufnr, extmark_id, text)
    end),
    on_error = vim.schedule_wrap(function(message)
      finish(current)
      if vim.api.nvim_buf_is_valid(bufnr) then vim.api.nvim_buf_del_extmark(bufnr, namespace, extmark_id) end
      vim.notify('voice: ' .. message, vim.log.levels.ERROR)
    end),
  })

  local pending = ''
  current.recorder = Recorder.start({
    sample_rate = sample_rate,
    on_audio = function(pcm)
      pending = pending .. pcm
      if #pending < chunk_bytes then return end
      current.connection:send_audio(pending, false)
      pending = ''
    end,
    on_end = function()
      -- the final chunk must contain at least one sample
      if pending == '' then pending = '\0\0' end
      current.connection:send_audio(pending, true)
      pending = ''
    end,
  })

  current.timer = assert(vim.uv.new_timer())
  current.timer:start(max_duration_ms, 0, vim.schedule_wrap(M.stop))

  vim.notify('voice: listening… (:Voice to stop, :Voice! to cancel)')
end

--- Stops recording and inserts the transcription once it arrives
function M.stop()
  if session == nil then return end
  session.timer:stop()
  session.recorder:stop()
  vim.notify('voice: transcribing…')
end

function M.cancel()
  if session == nil then return end
  local current = session
  finish(current)
  if vim.api.nvim_buf_is_valid(current.bufnr) then
    vim.api.nvim_buf_del_extmark(current.bufnr, namespace, current.extmark_id)
  end
  vim.notify('voice: cancelled')
end

function M.toggle()
  if session == nil then
    M.start()
  else
    M.stop()
  end
end

vim.api.nvim_create_user_command('Voice', function(args)
  if args.bang then
    M.cancel()
  else
    M.toggle()
  end
end, { bang = true, desc = 'Toggle voice input, or cancel with !' })

require('tuque.utils').map('n', '<leader>v', M.toggle, { desc = 'Toggle voice input' })

return M
