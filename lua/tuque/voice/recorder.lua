--- Records signed 16-bit little-endian mono PCM from the default PipeWire source

--- @class tuque.voice.Recorder
--- @field process vim.SystemObj
local Recorder = {}
Recorder.__index = Recorder

--- @class tuque.voice.RecorderOpts
--- @field sample_rate integer
--- @field on_audio fun(pcm: string) called from a fast event with whole samples
--- @field on_end fun() called from a fast event once all audio has been delivered

--- @param opts tuque.voice.RecorderOpts
--- @return tuque.voice.Recorder
function Recorder.start(opts)
  -- pipe reads may split a sample in half, so hold back the odd byte
  local leftover = ''

  local command =
    { 'pw-record', '--raw', '--rate', tostring(opts.sample_rate), '--channels', '1', '--format', 's16', '-' }
  local process = vim.system(command, {
    stdout = function(_, data)
      if data == nil then return opts.on_end() end

      data = leftover .. data
      local even_length = #data - #data % 2
      leftover = data:sub(even_length + 1)
      if even_length > 0 then opts.on_audio(data:sub(1, even_length)) end
    end,
  })

  return setmetatable({ process = process }, Recorder)
end

--- Stops recording, flushing any buffered audio before `on_end`
function Recorder:stop()
  if not self.process:is_closing() then self.process:kill('sigint') end
end

return Recorder
