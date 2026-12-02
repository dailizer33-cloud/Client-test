--!strict

-- Run this ModuleScript with a TestEZ client runner.
-- This test intentionally sends an invalid vector so no damage or valid shot is produced.
return function()
	describe("Client FireRequest integration", function()
		it("receives a server rejection for an invalid direction", function()
			local ReplicatedStorage = game:GetService("ReplicatedStorage")
			local HttpService = game:GetService("HttpService")
			local remotes = ReplicatedStorage:WaitForChild("Remotes")
			local fireRequest = remotes:WaitForChild("FireRequest")
			local shotConfirmed = remotes:WaitForChild("ShotConfirmed")
			expect(fireRequest:IsA("RemoteEvent")).to.equal(true)
			expect(shotConfirmed:IsA("RemoteEvent")).to.equal(true)

			local shotId = "test-invalid-vector-" .. HttpService:GenerateGUID(false)
			local received = false
			local accepted: boolean? = nil
			local reason: string? = nil

			local connection = (shotConfirmed :: RemoteEvent).OnClientEvent:Connect(function(data: any)
				if type(data) ~= "table" or data.shotId ~= shotId then return end
				received = true
				accepted = data.accepted
				reason = data.reason
			end)

			(fireRequest :: RemoteEvent):FireServer({
				shotId = shotId,
				origin = Vector3.zero,
				direction = Vector3.zero,
			})

			local deadline = os.clock() + 5
			while not received and os.clock() < deadline do
				task.wait()
			end
			connection:Disconnect()

			expect(received).to.equal(true)
			expect(accepted).to.equal(false)
			expect(reason).to.equal("invalid_vector")
		end)
	end)
end
