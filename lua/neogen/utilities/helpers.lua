local config = require("neogen.config")
return {
    notify = function(msg, log_level)
        vim.notify(msg, log_level, { title = "Neogen" })
    end,

    -- customlist completion delegates filtering and ordering to the callback.
    match_commands = function(prefix)
        local language = config.language(vim.bo.filetype)
        local matches = {}
        if language and type(language.parent) == "table" and type(language.data) == "table" then
            for name in pairs(language.parent) do
                if language.data[name] and vim.startswith(name, prefix or "") then
                    table.insert(matches, name)
                end
            end
        end
        table.sort(matches)
        return matches
    end,
}
