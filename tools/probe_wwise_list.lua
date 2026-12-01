-- The game's own Wwise sound events, read-only (nothing plays): which AkAudioEvent objects are
-- loaded right now, grouped by folder, each with the game's own data on whether it loops
-- (IsInfinite), how long it lasts and how far it carries, plus the game's volume settings.
-- The full list goes to wwise_events.txt in the mod folder; the UI events come back in full.
-- Needs no save: the title screen is enough. Pick an event for probe_wwise_play.lua from here.
--   powershell -ExecutionPolicy Bypass -File tools\dev.ps1 -File tools\probe_wwise_list.lua
local files = require("files")

local function live_name(o)
    local name = ""
    pcall(function() if o:IsValid() then name = o:GetFullName() end end)
    if name == "" or name:find("Default__", 1, true) then return nil end
    return name
end

-- The game's volume settings, as its Options screen holds them (read like gamesettings.lua).
local volumes = "settings unreadable"
pcall(function()
    local s
    local cdo = StaticFindObject("/Script/Phoenix.Default__PhoenixGameSettings")
    if cdo and cdo:IsValid() then s = cdo:GetPhoenixGameSettings() end
    if s and live_name(s) then
        volumes = string.format("effects %s, music %s, voice %s, menu reader %s, muted %s, mono %s",
            tostring(s.EffectsSoundVolume), tostring(s.MusicSoundVolume), tostring(s.VoiceSoundVolume),
            tostring(s.MenuReaderVolume), tostring(s.SoundMuted), tostring(s.MonoAudio))
    end
end)

local rows, folders = {}, {}
for _, ev in ipairs(FindAllOf("AkAudioEvent") or {}) do
    local name = live_name(ev)
    if name then
        local path = name:match("^%S+%s+(.+)$") or name
        local loops, shortest, longest, range
        pcall(function()
            loops, shortest, longest, range = ev.IsInfinite, ev.MinimumDuration, ev.MaximumDuration,
                ev.MaxAttenuationRadius
        end)
        local folder = path:match("^/Game/WWise/Events/([^/]+/?[^/]*)/") or path:match("^(.*)/") or "?"
        folders[folder] = (folders[folder] or 0) + 1
        rows[#rows + 1] = string.format("%s\tloops=%s\tseconds=%s-%s\trange=%s", path, tostring(loops),
            tostring(shortest), tostring(longest), tostring(range))
    end
end
table.sort(rows)
local f = io.open(files.runtime("wwise_events.txt"), "w")
if f then f:write(table.concat(rows, "\n"), "\n"); f:close() end

local summary = {}
for k, v in pairs(folders) do summary[#summary + 1] = k .. " " .. v end
table.sort(summary)
local ui = {}
for _, r in ipairs(rows) do
    if r:find("/Events/UI/", 1, true) then ui[#ui + 1] = (r:gsub("^/Game/WWise/Events/", "")) end
end
return string.format("%d events loaded; volumes: %s\nfolders: %s\nUI events:\n%s", #rows, volumes,
    table.concat(summary, ", "), table.concat(ui, "\n"))
