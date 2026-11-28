--!strict
local M = {}

export type Entry = {
	kind: string,
	path: string,
	volume: number,
	priority: number,
	wait: boolean?,
}

export type Queue = {
	mode: string,
	size: number,
	playing: boolean,
	pending: Entry?,
	fifo: { Entry },
	push: (self: Queue, entry: Entry) -> string,
	finish: (self: Queue) -> Entry?,
	depth: (self: Queue) -> number,
	is_playing: (self: Queue) -> boolean,
	set_mode: (self: Queue, mode: string, size: number) -> (),
}

function M.new(mode: string, size: number): Queue
	local q: Queue = {
		mode = mode,
		size = math.max(1, size or 1),
		playing = false,
		pending = nil,
		fifo = {},
		push = nil :: any,
		finish = nil :: any,
		depth = nil :: any,
		is_playing = nil :: any,
		set_mode = nil :: any,
	}

	function q:push(entry: Entry): string
		if not self.playing then
			self.playing = true
			return "play"
		end
		if entry.wait == true then
			if self.pending == nil then
				self.pending = entry
				return "pending"
			end
			if #self.fifo < self.size then
				table.insert(self.fifo, entry)
				return "queued"
			end
			return "dropped"
		end
		if self.mode == "drop" then
			return "dropped"
		end
		if self.mode == "fifo" then
			if #self.fifo < self.size then
				table.insert(self.fifo, entry)
				return "queued"
			end
			return "dropped"
		end
		-- priority: keep one pending; a test sound is never displaced by an event
		if self.pending == nil then
			self.pending = entry
			return "pending"
		end
		if self.pending.wait == true then
			return "dropped"
		end
		if entry.priority > self.pending.priority then
			self.pending = entry
			return "replaced"
		end
		return "dropped"
	end

	function q:finish(): Entry?
		local next_entry = self.pending
		self.pending = nil
		if next_entry == nil and #self.fifo > 0 then
			next_entry = table.remove(self.fifo, 1)
		end
		if next_entry ~= nil then
			self.playing = true
			return next_entry
		end
		self.playing = false
		return nil
	end

	function q:depth(): number
		local n = if self.playing then 1 else 0
		if self.pending ~= nil then
			n += 1
		end
		return n + #self.fifo
	end

	function q:is_playing(): boolean
		return self.playing
	end

	function q:set_mode(mode: string, size: number): ()
		self.mode = mode
		self.size = math.max(1, size or 1)
	end

	return q
end

return M
