-- Values chosen in the Settings app: settings/defaults.json, then settings.json on top.
-- Returns a table: { gapsIn = 6, shadow = true, ... }
-- Both files are flat JSON with numbers and true / false only. A missing or
-- unreadable value is nil: hl.config then keeps the ML4W value.

local root = os.getenv("HOME") .. "/.config/hypr-custom/"
local values = {}

for _, path in ipairs({ root .. "settings/defaults.json", root .. "settings.json" }) do
    local f = io.open(path)
    if f then
        for key, text in f:read("*a"):gmatch('"(%w+)"%s*:%s*([%w.+-]+)') do
            local value = tonumber(text)
            if text == "true" then value = true elseif text == "false" then value = false end
            -- a value of the wrong type is ignored
            if value ~= nil and (values[key] == nil or type(value) == type(values[key])) then
                values[key] = value
            end
        end
        f:close()
    end
end

return values
