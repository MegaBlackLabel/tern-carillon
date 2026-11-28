--!strict
local M = {}

export type Entry = { [string]: any }

export type Diagnostics = {
	limit: number,
	items: { Entry },
	add: (self: Diagnostics, entry: Entry) -> (),
	snapshot: (self: Diagnostics) -> { Entry },
	clear: (self: Diagnostics) -> (),
}

function M.new(limit: number?): Diagnostics
	local d: Diagnostics = {
		limit = limit or 50,
		items = {},
		add = nil :: any,
		snapshot = nil :: any,
		clear = nil :: any,
	}

	function d:add(entry: Entry): ()
		table.insert(self.items, entry)
		while #self.items > self.limit do
			table.remove(self.items, 1)
		end
	end

	function d:snapshot(): { Entry }
		local out: { Entry } = {}
		for i, item in self.items do
			out[i] = item
		end
		return out
	end

	function d:clear(): ()
		self.items = {}
	end

	return d
end

return M
