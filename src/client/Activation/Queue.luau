-- Stable priority within one burst. A later snapshot cannot interrupt the
-- on-screen scene. A backlog gets compact, readable confirmations instead.
local Queue = {}
Queue.__index = Queue

function Queue.new()
	return setmetatable({ pending = {}, seen = {}, serial = 0, played = {} }, Queue)
end

function Queue:push(job, spec, round, preview)
	local key = job.id .. "/" .. job.actor .. "/" .. job.mode
	if job.seq then
		if (self.seen[key] or -1) >= job.seq then return false end
		self.seen[key] = job.seq
	end
	self.serial += 1
	job.order = self.serial
	job.spec = spec
	job.acquire = job.mode == "acquire" or job.mode == "unlock"
	local repeatable = job.mode == "join" or job.mode == "ward" or job.mode == "attack" or job.mode == "charge"
	job.short = not preview and repeatable and self.played[key] == round
	self.played[key] = round
	job.priority = if job.short then 0 elseif job.mode == "unlock" then 50
		elseif job.mode == "acquire" then 5 else spec.grade * 10
	local queue = self.pending
	local index = #queue + 1
	while index > 1 and queue[index - 1].priority < job.priority do
		index -= 1
	end
	table.insert(queue, index, job)
	return true
end

function Queue:pop()
	if #self.pending == 0 then return nil end
	return table.remove(self.pending, 1)
end

function Queue:clear()
	table.clear(self.pending)
	table.clear(self.seen)
	table.clear(self.played)
	self.serial = 0
end

return Queue
