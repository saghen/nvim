local M = {}

--- @param value integer
--- @param byte_count integer
--- @return string
local function little_endian(value, byte_count)
  local bytes = {}
  for index = 1, byte_count do
    bytes[index] = string.char(bit.band(bit.rshift(value, (index - 1) * 8), 0xff))
  end
  return table.concat(bytes)
end

--- Wraps signed 16-bit little-endian mono PCM in a WAV container
--- @param pcm string
--- @param sample_rate integer
--- @return string
function M.encode(pcm, sample_rate)
  return table.concat({
    'RIFF',
    little_endian(36 + #pcm, 4),
    'WAVE',
    'fmt ',
    little_endian(16, 4), -- fmt chunk size
    little_endian(1, 2), -- PCM
    little_endian(1, 2), -- channels
    little_endian(sample_rate, 4),
    little_endian(sample_rate * 2, 4), -- byte rate
    little_endian(2, 2), -- block align
    little_endian(16, 2), -- bits per sample
    'data',
    little_endian(#pcm, 4),
    pcm,
  })
end

return M
