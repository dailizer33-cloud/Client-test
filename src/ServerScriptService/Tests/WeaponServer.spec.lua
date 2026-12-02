--!strict

-- Run this ModuleScript with a TestEZ server runner.
return function()
	describe("WeaponServer / DefenseTestHarness integration", function()
		local ServerScriptService = game:GetService("ServerScriptService")
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local Players = game:GetService("Players")

		local function getTestPlayer(): Player
			local player = Players:GetPlayers()[1]
			expect(player ~= nil).to.equal(true)
			return player :: Player
		end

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

		it("rejects a missing internal payload before gameplay validation", function()
			local processor = ServerScriptService:FindFirstChild("ProcessServerShot")
			expect(processor ~= nil).to.equal(true)
			expect(processor:IsA("BindableFunction")).to.equal(true)

			local result = (processor :: BindableFunction):Invoke(getTestPlayer(), nil)

			expect(result.accepted).to.equal(false)
			expect(result.reason).to.equal("invalid_internal_input")
		end)

		it("rejects an unapproved source instead of treating it as a harness request", function()
			local processor = ServerScriptService:FindFirstChild("ProcessServerShot")
			expect(processor ~= nil).to.equal(true)
			expect(processor:IsA("BindableFunction")).to.equal(true)

			local result = (processor :: BindableFunction):Invoke(getTestPlayer(), {
				shotId = "test-invalid-source",
				direction = Vector3.new(0, 0, -1),
				source = "client_telemetry",
			})

			expect(result.accepted).to.equal(false)
			expect(result.reason).to.equal("invalid_internal_input")
		end)

		it("rejects an empty shotId without touching character or raycast state", function()
			local processor = ServerScriptService:FindFirstChild("ProcessServerShot")
			expect(processor ~= nil).to.equal(true)
			expect(processor:IsA("BindableFunction")).to.equal(true)

			local result = (processor :: BindableFunction):Invoke(getTestPlayer(), {
				shotId = "",
				direction = Vector3.new(0, 0, -1),
				source = "test_harness",
			})

			expect(result.accepted).to.equal(false)
			expect(result.reason).to.equal("invalid_shot_id")
		end)

		it("rejects a shotId longer than the server limit", function()
			local processor = ServerScriptService:FindFirstChild("ProcessServerShot")
			expect(processor ~= nil).to.equal(true)
			expect(processor:IsA("BindableFunction")).to.equal(true)

			local result = (processor :: BindableFunction):Invoke(getTestPlayer(), {
				shotId = string.rep("x", 81),
				direction = Vector3.new(0, 0, -1),
				source = "test_harness",
			})

			expect(result.accepted).to.equal(false)
			expect(result.reason).to.equal("invalid_shot_id")
		end)

		it("rejects a zero-length direction", function()
			local processor = ServerScriptService:FindFirstChild("ProcessServerShot")
			expect(processor ~= nil).to.equal(true)
			expect(processor:IsA("BindableFunction")).to.equal(true)

			local result = (processor :: BindableFunction):Invoke(getTestPlayer(), {
				shotId = "test-zero-direction",
				direction = Vector3.zero,
				source = "test_harness",
			})

			expect(result.accepted).to.equal(false)
			expect(result.reason).to.equal("invalid_vector")
		end)

		it("rejects a non-finite or abnormally large direction", function()
			local processor = ServerScriptService:FindFirstChild("ProcessServerShot")
			expect(processor ~= nil).to.equal(true)
			expect(processor:IsA("BindableFunction")).to.equal(true)

			local result = (processor :: BindableFunction):Invoke(getTestPlayer(), {
				shotId = "test-large-direction",
				direction = Vector3.new(1e7, 0, 0),
				source = "test_harness",
			})

			expect(result.accepted).to.equal(false)
			expect(result.reason).to.equal("invalid_vector")
		end)

		it("does not expose a client-callable test harness RemoteEvent", function()
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local testRemote = remotes and remotes:FindFirstChild("DefenseTestCommand")
			expect(testRemote == nil).to.equal(true)
		end)
	end)
end
