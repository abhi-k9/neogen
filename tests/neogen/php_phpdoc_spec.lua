local specs = require("tests.utils.specs")

describe("PHPDoc", function()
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
