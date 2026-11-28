--!nonstrict
-- A fake `tern` + `cx` pair for testing the plugin outside Tern.
local M = {}

local function concat_args(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring(select(i, ...))
	end
	return table.concat(parts, " ")
end

local function json_escape(text)
	text = string.gsub(text, "\\", "\\\\")
	text = string.gsub(text, '"', '\\"')
	text = string.gsub(text, "\n", "\\n")
	text = string.gsub(text, "\r", "\\r")
	text = string.gsub(text, "\t", "\\t")
	return '"' .. text .. '"'
end

local function is_array(value)
	local count = 0
	for key in value do
		if type(key) ~= "number" then
			return false
		end
		count += 1
	end
	for i = 1, count do
		if value[i] == nil then
			return false
		end
	end
	return true
end

local function encode(value, pretty, depth)
	depth = depth or 0
	local kind = type(value)
	if kind == "nil" then
		return "null"
	elseif kind == "boolean" or kind == "number" then
		return tostring(value)
	elseif kind == "string" then
		return json_escape(value)
	elseif kind == "table" then
		local pad = if pretty then string.rep("  ", depth) else ""
		local pad_in = if pretty then string.rep("  ", depth + 1) else ""
		local sep = if pretty then ",\n" else ","
		if is_array(value) then
			if #value == 0 then
				return "[]"
			end
			local parts = {}
			for i, item in value do
				parts[i] = pad_in .. encode(item, pretty, depth + 1)
			end
			return "[\n" .. table.concat(parts, sep) .. "\n" .. pad .. "]"
		end
		local keys = {}
		for key in value do
			table.insert(keys, tostring(key))
		end
		table.sort(keys)
		if #keys == 0 then
			return "{}"
		end
		local parts = {}
		for i, key in keys do
			parts[i] = pad_in .. json_escape(key) .. (if pretty then ": " else ":") .. encode(value[key], pretty, depth + 1)
		end
		return "{\n" .. table.concat(parts, sep) .. "\n" .. pad .. "}"
	end
	return "null"
end

function M.new(options)
	options = options or {}
	local t = {}
	local files = options.files or {}
	local kv_store = options.kv or {}

	t.plugin = {
		id = "carillon",
		dir = options.dir or "C:/plugin",
		data = options.data or "C:/data",
	}
	t.runtime = { os = options.os or "linux", jit = false }
	t.files = files

	t.fs = {
		files = files,
		read = function(path, max)
			local text = files[path]
			if text == nil then
				error("not found: " .. path)
			end
			if max ~= nil and #text > max then
				error("too large: " .. path)
			end
			return text
		end,
		write = function(path, text)
			files[path] = text
		end,
		exists = function(path)
			return files[path] ~= nil
		end,
		list = function(path)
			local out = {}
			local prefix = path
			if string.sub(prefix, -1) ~= "/" and string.sub(prefix, -1) ~= "\\" then
				prefix ..= "/"
			end
			for name in files do
				if string.sub(name, 1, #prefix) == prefix then
					local rest = string.sub(name, #prefix + 1)
					if string.find(rest, "[/\\]") == nil and rest ~= "" then
						table.insert(out, rest)
					end
				end
			end
			table.sort(out)
			return out
		end,
		mkdir = function() end,
		remove = function(path)
			files[path] = nil
		end,
	}

	t.kv = {
		store = kv_store,
		get = function(key)
			return kv_store[key]
		end,
		set = function(key, value)
			kv_store[key] = value
		end,
	}

	t.logs = { warn = {}, info = {}, error = {} }
	t.log = {
		debug = function() end,
		info = function(...)
			table.insert(t.logs.info, concat_args(...))
		end,
		warn = function(...)
			table.insert(t.logs.warn, concat_args(...))
		end,
		error = function(...)
			table.insert(t.logs.error, concat_args(...))
		end,
	}

	t._now = options.now or 1000000
	t.now = function()
		return t._now
	end
	t.advance = function(ms)
		t._now += ms
	end

	t.getenv = function(name)
		return (options.env or {})[name]
	end
	t.sha256 = function()
		return string.rep("a", 64)
	end
	t.json = {
		encode = function(value, pretty)
			return encode(value, pretty == true, 0)
		end,
		decode = function()
			return nil
		end,
	}
	t.ui = {
		span = function(text, style)
			return { text = text, style = style }
		end,
		text = function(spans)
			return { kind = "text", spans = spans }
		end,
		row = function(children)
			return { kind = "row", children = children }
		end,
		col = function(children)
			return { kind = "col", children = children }
		end,
		lines = function(children)
			return { kind = "lines", children = children }
		end,
		section = function(head, children)
			return { kind = "section", head = head, children = children }
		end,
		kv = function(items)
			return { kind = "kv", items = items }
		end,
		button = function(text, props)
			return { kind = "button", text = text, props = props }
		end,
		path = function(path, cwd)
			return { text = path, cwd = cwd, style = "path" }
		end,
	}

	t._panes = options.panes or {}
	t._agents = options.agents or {}
	t._hosts = options.hosts or {}
	t._tabs = options.tabs or {}
	t._window_key = options.window_key or "w1"
	t.toasts = {}
	t.opens = {}
	t.picks = {}
	t.prompts = {}
	t._pending_pick = nil
	t._pending_prompt = nil

	local cx = {}
	cx.session = {
		panes = function()
			return t._panes
		end,
		pane = function(_, id)
			for _, pane in t._panes do
				if pane.pane == id then
					return pane
				end
			end
			return nil
		end,
		tabs = function()
			return t._tabs
		end,
		focused = function()
			for _, pane in t._panes do
				if pane.focused then
					return pane.pane
				end
			end
			return nil
		end,
	}
	cx.agents = {
		list = function()
			return t._agents
		end,
	}
	cx.hosts = {
		list = function()
			return t._hosts
		end,
	}
	t.canvas_panes = {}
	t.canvas_sets = {}
	t.canvas_list = options.canvas_list or {}
	t.canvas_unavailable = options.canvas_unavailable == true
	cx.canvas = {
		open = function(_, spec)
			if t.canvas_unavailable then
				return nil, "no canvas"
			end
			table.insert(t.canvas_panes, spec)
			return 900 + #t.canvas_panes - 1, nil
		end,
		set = function(_, pane, change)
			if t.canvas_unavailable then
				error("no canvas")
			end
			table.insert(t.canvas_sets, { pane = pane, change = change })
		end,
		list = function()
			return t.canvas_list
		end,
	}
	cx.window_key = function()
		return t._window_key
	end
	cx.source = "old"
	cx.toast = function(self, level, text, sub)
		table.insert(t.toasts, { source = self.source, level = level, text = text, sub = sub })
	end
	cx.open = function(_, target)
		table.insert(t.opens, target)
	end
	cx.pick = function(_, pick_options)
		table.insert(t.picks, pick_options)
		return {
			next = function(_, fn)
				t._pending_pick = { options = pick_options, fn = fn }
			end,
		}
	end
	cx.prompt = function(_, prompt_options)
		table.insert(t.prompts, prompt_options)
		return {
			next = function(_, fn)
				t._pending_prompt = { options = prompt_options, fn = fn }
			end,
		}
	end
	t.cx = cx
	local function fresh_cx()
		local fresh = {}
		for key, value in cx do
			fresh[key] = value
		end
		fresh.source = "fresh"
		return fresh
	end
	t.resolve_pick = function(item)
		local pending = t._pending_pick
		t._pending_pick = nil
		if pending ~= nil then
			pending.fn(item, nil, fresh_cx())
		end
	end
	t.resolve_prompt = function(text)
		local pending = t._pending_prompt
		t._pending_prompt = nil
		if pending ~= nil then
			pending.fn(text, nil, fresh_cx())
		end
	end

	t.timers = {}
	t.timer = function(ms, fn)
		local timer = { ms = ms, fn = fn, cancelled = false }
		table.insert(t.timers, timer)
		return {
			cancel = function()
				timer.cancelled = true
			end,
		}
	end
	t.run_timer = function()
		while #t.timers > 0 do
			local timer = table.remove(t.timers, 1)
			if not timer.cancelled then
				timer.fn(cx)
				return true
			end
		end
		return false
	end
	t.run_timers = function(n)
		for _ = 1, (n or 1) do
			if not t.run_timer() then
				break
			end
		end
	end

	t.commands = {}
	t.command = function(def)
		t.commands[def.id] = def
	end
	t.events = {}
	t.on = function(name, fn)
		t.events[name] = t.events[name] or {}
		table.insert(t.events[name], fn)
	end
	t.emit = function(name, ev)
		for _, fn in t.events[name] or {} do
			if name == "window_start" or name == "unload" then
				fn(cx)
			else
				fn(ev, cx)
			end
		end
	end

	t.status_fn = nil
	t.refreshes = 0
	t.chrome = {
		status = function(fn)
			t.status_fn = fn
		end,
		refresh = function()
			t.refreshes += 1
		end,
	}

	t.process = {
		runs = {},
		auto = options.auto ~= false,
		handler = options.process_handler,
		run = function(argv, a, b)
			local callback, process_options
			if type(a) == "function" then
				callback = a
				process_options = {}
			else
				process_options = a or {}
				callback = b
			end
			local record = { argv = argv, options = process_options, cb = callback }
			table.insert(t.process.runs, record)
			if t.process.handler ~= nil and t.process.handler(record, t) then
				return
			end
			if t.process.auto and callback ~= nil then
				local stdout = ""
				if argv[1] == "sh" and argv[2] == "-c" then
					stdout = "pw-play\n"
				end
				callback({ status = 0, stdout = stdout, stderr = "", timed_out = false })
			end
		end,
		release = function(index, result)
			local record = t.process.runs[index]
			if record ~= nil and record.cb ~= nil then
				local callback = record.cb
				record.cb = nil
				callback(result or { status = 0, stdout = "", stderr = "", timed_out = false })
			end
		end,
	}

	return t
end

return M
