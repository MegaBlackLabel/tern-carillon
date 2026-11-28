--!nonstrict
-- Tiny assertion harness for the Luau CLI (no io/os.exit there).
local H = {}
local tests = {}
local failures = 0

function H.test(name, fn)
	tests[#tests + 1] = { name = name, fn = fn }
end

local function repr(v)
	if type(v) == "string" then
		return "'" .. v .. "'"
	end
	return tostring(v)
end

local function deep_eq(a, b)
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deep_eq(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function H.eq(actual, expected, msg)
	if not deep_eq(actual, expected) then
		error((msg or "values differ") .. ": expected " .. repr(expected) .. ", got " .. repr(actual), 2)
	end
end

function H.ok(value, msg)
	if not value then
		error(msg or "expected truthy", 2)
	end
end

function H.fails(fn, msg)
	local ok = pcall(fn)
	if ok then
		error(msg or "expected a failure", 2)
	end
end

function H.run()
	local passed = 0
	for _, test in tests do
		local ok, err = pcall(test.fn)
		if ok then
			passed += 1
			print("ok  " .. test.name)
		else
			failures += 1
			print("FAIL " .. test.name .. "\n     " .. tostring(err))
		end
	end
	print(string.format("\n%d passed, %d failed", passed, failures))
	if failures > 0 then
		error("test suite failed")
	end
end

return H
