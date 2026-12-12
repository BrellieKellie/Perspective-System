
-- Perspective System (Server)
-- Adapted from script FirstPersonArms (who is the original creator of this???)
-- Created by @LunixHenry2040
-- November 2026


--------------------------------------------------------------------------------
-- Declarations
--------------------------------------------------------------------------------

--// Services
local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Constants
const UPDATE_RATE = 1 / 10

--// Replicated Storage
local RSBindablesF = ReplicatedStorage:WaitForChild("Bindables")
local SystemBindablesF = RSBindablesF:WaitForChild("PerspectiveSystem")

local PointRE = SystemBindablesF:WaitForChild("Point")


--------------------------------------------------------------------------------
-- Functions
-------------------------------------------------------------------------------- 

--// Point Syncing

-- Handle point syncing request from a client.
function onPointSyncRequest(Player : Player, jointsTable : {Motor6D}, goalsTable : {CFrame}, alphasTable : {number})
	
	-- Fire all clients other than the requester
	for _, otherPlayer : Player in Players:GetPlayers() do
		if otherPlayer ~= Player then
			PointRE:FireClient(otherPlayer, jointsTable, goalsTable, alphasTable)
		end
	end
	
end

PointRE.OnServerEvent:Connect(onPointSyncRequest)