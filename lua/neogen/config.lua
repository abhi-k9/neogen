local config = { _data = {} }

config.get = function()
    return config._data
end

-- Completion and template lookup can run before setup or for a disabled filetype.
function config.language(ft)
    local languages = config.get().languages
    local language = languages and languages[ft]
    if type(language) == "table" then
        return language
    end
end

-- Each filetype owns its active rules, even when two modules share a
-- convention or alias. Copy once on load, keeping callback identities.
local function load_language(ft, override)
    local ok, bundled = pcall(require, "neogen.configurations." .. ft)
    if ok and type(bundled) == "table" then
        if override == nil then
            override = bundled
        elseif type(override) == "table" then
            override = vim.tbl_deep_extend("keep", override, bundled)
        end
    end
    return vim.deepcopy(override)
end

config.setup = function(default, user)
    local data = vim.tbl_deep_extend("keep", user or {}, default)
    -- Deep extension can reuse default.languages. Keep lazy loads out of it.
    local languages = {}
    for ft, conf in pairs(data.languages) do
        languages[ft] = load_language(ft, conf)
    end

    -- Load other bundled languages on first access. A custom filetype can supply
    -- its entire configuration through setup() without a module on disk.
    data.languages = setmetatable(languages, {
        __index = function(langs, ft)
            local ft_config = load_language(ft)
            rawset(langs, ft, ft_config)
            return ft_config
        end,
    })
    config._data = data
    return data
end

return config
