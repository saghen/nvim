--- WebSocket session with the Speechify voice typing API, via websocat
--- https://ce-voice-typing-eu.speechify.dev/docs

local wav = require('tuque.voice.wav')

local url = 'wss://ce-voice-typing-eu.speechify.dev/ws'
--- Cloudflare's dummy token, accepted when the server uses a Turnstile test secret key
local turnstile_token = 'XXXX.DUMMY.TOKEN.XXXX'

--- @class tuque.voice.Context
--- @field app_name string
--- @field page_title string
--- @field field_type 'Email' | 'Chat' | 'Search' | 'Code' | 'Document' | 'Comment' | 'Form' | 'Unknown'
--- @field visible_text { element_type: string, text: string }[]
--- @field before_cursor? string
--- @field after_cursor? string

--- @class tuque.voice.ConnectionOpts
--- @field sample_rate integer
--- @field context tuque.voice.Context
--- @field on_final fun(text: string) called from a fast event
--- @field on_error fun(message: string) called from a fast event

--- @class tuque.voice.Connection
--- @field opts tuque.voice.ConnectionOpts
--- @field process vim.SystemObj
--- @field sent_samples integer
--- @field done boolean
local Connection = {}
Connection.__index = Connection

--- @param opts tuque.voice.ConnectionOpts
--- @return tuque.voice.Connection
function Connection.open(opts)
  local self = setmetatable({ opts = opts, sent_samples = 0, done = false }, Connection)

  local pending_line = ''
  local stderr = {}
  -- text mode sends each stdin line as a message and prints each received message on its own line
  local command = { 'websocat', '--text', '--buffer-size', tostring(1024 * 1024), url }
  self.process = vim.system(command, {
    stdin = true,
    stdout = function(_, data)
      if data == nil then return end
      local lines = vim.split(pending_line .. data, '\n', { plain = true })
      pending_line = table.remove(lines)
      for _, line in ipairs(lines) do
        if line ~= '' then self:on_line(line) end
      end
    end,
    stderr = function(_, data)
      if data ~= nil then table.insert(stderr, data) end
    end,
  }, function(result)
    if self.done then return end
    local message = vim.trim(table.concat(stderr))
    if message == '' then message = 'connection closed (exit code ' .. result.code .. ')' end
    self:fail(message)
  end)

  self:send({ TurnstileToken = { token = turnstile_token } })
  self:send({
    ClientInformation = {
      client_name = 'liam-neovim',
      client_version = tostring(vim.version()),
      client_use_case = 'VoiceTyping',
      -- the server detects speech boundaries, so we can stream audio continuously
      use_backend_vad = true,
      store_dictation_data = false,
      privacy_mode = true,
    },
  })
  self:send({ Context = opts.context })

  return self
end

--- @param message table
function Connection:send(message)
  if self.done or self.process:is_closing() then return end
  self.process:write(vim.json.encode(message) .. '\n')
end

--- @param pcm string signed 16-bit little-endian mono samples
--- @param is_final boolean
function Connection:send_audio(pcm, is_final)
  local sample_rate = self.opts.sample_rate
  local sample_count = #pcm / 2

  local file = wav.encode(pcm, sample_rate)
  local bytes = {}
  for index = 1, #file do
    bytes[index] = file:byte(index)
  end

  self:send({
    AudioChunk = {
      data = bytes,
      start_time = self.sent_samples / sample_rate,
      end_time = (self.sent_samples + sample_count) / sample_rate,
      is_final = is_final,
    },
  })
  self.sent_samples = self.sent_samples + sample_count
end

--- @param line string
function Connection:on_line(line)
  local ok, message = pcall(vim.json.decode, line)
  if not ok or type(message) ~= 'table' then return end

  if message.FinalTranscription ~= nil then
    self:close()
    self.opts.on_final(message.FinalTranscription)
  elseif message.Error ~= nil then
    self:fail(message.Error)
  elseif message.Close ~= nil then
    self:fail('server closed the session: ' .. tostring(message.Close[2]))
  end
end

--- @param message string
function Connection:fail(message)
  if self.done then return end
  self:close()
  self.opts.on_error(message)
end

function Connection:close()
  if self.done then return end
  self.done = true
  if not self.process:is_closing() then self.process:kill('sigterm') end
end

return Connection
