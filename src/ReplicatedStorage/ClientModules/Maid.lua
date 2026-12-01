--!strict

local Maid = {}
Maid.__index = Maid

export type Maid = {
	GiveTask: (self: Maid, taskObject: any) -> any,
	DoCleaning: (self: Maid) -> (),
	Destroy: (self: Maid) -> (),
}

function Maid.new(): Maid
	return setmetatable({
		_tasks = {},
	}, Maid)
end

function Maid:GiveTask(taskObject: any)
	table.insert(self._tasks, taskObject)
	return taskObject
end

function Maid:DoCleaning()
	for index = #self._tasks, 1, -1 do
		local taskObject = self._tasks[index]

		if typeof(taskObject) == "RBXScriptConnection" then
			if taskObject.Connected then
				taskObject:Disconnect()
			end
		elseif typeof(taskObject) == "Instance" then
			taskObject:Destroy()
		elseif type(taskObject) == "function" then
			taskObject()
		elseif type(taskObject) == "thread" then
			task.cancel(taskObject)
		end

		self._tasks[index] = nil
	end
end

function Maid:Destroy()
	self:DoCleaning()
end

return Maid
