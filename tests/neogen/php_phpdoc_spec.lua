local specs = require("tests.utils.specs")

describe("PHPDoc", function()
    it("ignores closure returns and bare exits while retaining conditional values", function()
        local source = [[<?php
function |cursor|run($x) {
    $callback = function () { return 42; };
    if ($x) { return; }
}]]
        assert.is_nil(specs.make_docstring(source, "php"):find("@return "))
        local conditional = [[<?php
function |cursor|run($x) {
    if ($x) { return 1; } else { return 2; }
}]]
        local result = specs.make_docstring(conditional, "php")
        local _, count = result:gsub("@return ", "")
        assert.equal(1, count)
    end)

    it("keeps PHP variable names between native snippet placeholders", function()
        -- A literal PHP dollar sign and an LSP tabstop both start with "$".
        local source = [[<?php
function test($data, $message) {|cursor|
    return $data;
}]]
        local expected = [[<?php
/**
 * [TODO:description]
 *
 * @param [TODO:parameter] $data [TODO:description]
 * @param [TODO:parameter] $message [TODO:description]
 * @return [TODO:return]
 */
function test($data, $message) {
    return $data;
}]]
        assert.equal(expected, specs.make_docstring(source, "php"))
    end)
end)
