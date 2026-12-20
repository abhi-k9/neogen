-- Test builds execute Lua or compile native code from these repositories.
-- Fetch only the reviewed commit. A moved release tag cannot change the build.
return function(repo, revision, path)
    local function git(...)
        local result = vim.system({ "git", "-C", path, ... }, { text = true }):wait()
        assert(result.code == 0, result.stderr)
    end
    assert(vim.fn.mkdir(path, "p") == 1, "Cannot create test checkout: " .. path)
    git("init", "--quiet")
    git("fetch", "--quiet", "--depth=1", "https://github.com/" .. repo, revision)
    git("checkout", "--quiet", "--detach", revision)
end
