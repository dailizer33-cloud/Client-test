--!strict

-- Run this ModuleScript with a TestEZ server runner.
return function()
	describe("WeaponServer / DefenseTestHarness integration", function()
		local ServerScriptService = game:GetService("ServerScriptService")
		local ReplicatedStorage = game:GetService("ReplicatedStorage")

		it("exposes the server-only ProcessServerShot BindableFunction", function()
			local processor = ServerScriptService:FindFirstChild("ProcessServerShot")
			expect(processor ~= nil).to.equal(true)
			expect(processor:IsA("BindableFunction")).to.equal(true)
		end)

		it("exposes the Studio command BindableEvent for the harness", function()
			local command = ServerScriptService:FindFirstChild("DefenseTestCommand")
			expect(command ~= nil).to.equal(true)
			expect(command:IsA("BindableEvent")).to.equal(true)
		end)

		it("keeps FireRequest and ShotConfirmed as RemoteEvents", function()
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			expect(remotes ~= nil).to.equal(true)
			local fireRequest = remotes and remotes:FindFirstChild("FireRequest")
			local shotConfirmed = remotes and remotes:FindFirstChild("ShotConfirmed")
			expect(fireRequest ~= nil).to.equal(true)
			expect(shotConfirmed ~= nil).to.equal(true)
			expect(fireRequest:IsA("RemoteEvent")).to.equal(true)
			expect(shotConfirmed:IsA("RemoteEvent")).to.equal(true)
		end)

		it("rejects a non-Player caller through the BindableFunction", function()
			local processor = ServerScriptService:FindFirstChild("ProcessServerShot")
			expect(processor ~= nil).to.equal(true)
			expect(processor:IsA("BindableFunction")).to.equal(true)

			local probe = Instance.new("Folder")
			local result = (processor :: BindableFunction):Invoke(probe, {})
			probe:Destroy()

			expect(result.accepted).to.equal(false)
			expect(result.reason).to.equal("invalid_player")
		end)

		it("does not expose a client-callable test harness RemoteEvent", function()
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local testRemote = remotes and remotes:FindFirstChild("DefenseTestCommand")
			expect(testRemote == nil).to.equal(true)
		end)
	end)
end
