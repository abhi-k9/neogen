local generate = require("tests.utils.specs").make_docstring

describe("Python function scope", function()
    it("only documents yields and exceptions from the selected function", function()
        local source = [[def |cursor|outer():
    def inner():
        yield 1
        raise InnerError()
    class Example:
        raise ClassError()
    return 42]]
        local expected = [[def outer():
    """[TODO:description]

    Returns:
        [TODO:return]
    """
    def inner():
        yield 1
        raise InnerError()
    class Example:
        raise ClassError()
    return 42]]
        assert.equal(expected, generate(source, "python"))
    end)

    it("keeps exception names in order and skips causes and bare re-raises", function()
        local source = [[def |cursor|validate():
    if missing:
        raise errors.Missing
    if wrong:
        raise ValueError("bad") from AnotherError()
    if invalid:
        raise errors.Missing()
    raise]]
        local pattern = 'Raises:\n        errors.Missing: %[%w+:throw%]\n        ValueError: %[%w+:throw%]\n    """'
        assert.matches(pattern, generate(source, "python"))
    end)

    it("omits a typed method receiver and keeps the first untyped argument", function()
        local source = [[class Store:
    def |cursor|save(self: Store, value):
        pass]]
        local result = generate(source, "python")
        assert.matches("value %(%[TODO:parameter%]%)", result)
        assert.is_nil(result:find("self: %[TODO:"))
    end)

    it("keeps all parameters when staticmethod is below another decorator", function()
        local source = [[class Store:
    @decorator
    @staticmethod
    def |cursor|create(value):
        pass]]
        assert.matches("value %(%[TODO:parameter%]%)", generate(source, "python"))
    end)

    it("keeps the first argument of a decorated helper nested in a method", function()
        local source = [[class Store:
    def method(self):
        @memoize
        def |cursor|inner(value):
            return value]]
        local result = generate(source, "python")
        assert.matches("value %(%[TODO:parameter%]%)", result)
        assert.matches("Returns:", result)
    end)

    it("documents direct instance attributes without picking up other objects", function()
        local source = [[class |cursor|Store:
    def update(this, other):
        this.count = 1
        other.extra = 2
        this.child.name = "test"
    @property
    def value(self):
        self.cached = 1]]
        local result = generate(source, "python")
        assert.matches("count: %[%w+:attribute%]", result)
        assert.matches("cached: %[%w+:attribute%]", result)
        assert.is_nil(result:find("extra: "))
        assert.is_nil(result:find("name: "))
    end)

    it("pairs NumPy attribute descriptions with their class or instance type hints", function()
        local source = [=[class |cursor|Point:
    x: float
    label = None
    def __init__(self):
        self.x = 1
        self.tags: list[str] = []]=]
        local expected = [=[class Point:
    """[TODO:description]

    Attributes
    ----------
    x : float
        [TODO:description]
    label : [TODO:type]
        [TODO:description]
    tags : list[str]
        [TODO:description]

    """
    x: float
    label = None
    def __init__(self):
        self.x = 1
        self.tags: list[str] = []]=]
        assert.equal(expected, generate(source, "python", { annotation_convention = { python = "numpydoc" } }))
    end)
end)
