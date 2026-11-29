
-- Perspective System (Client)
-- Adapted from script FirstPersonArms (who is the original creator of this???)
-- Created by @LunixHenry2040
-- November 2026


---------------------------------------------------- Declarations
-------------------------- Services
local RunService = game:GetService("RunService")

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")



-------------------------- Player
local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local Mouse = Player:GetMouse()
local Camera = workspace.CurrentCamera


------ Character
local Character = Player.Character or Player.CharacterAdded:Wait()

local Humanoid : Humanoid = Character:WaitForChild("Humanoid")
local HumanoidRootPart : BasePart = Character:WaitForChild("HumanoidRootPart")

local Head : BasePart = Character:WaitForChild("Head")
local Torso : BasePart = Character:WaitForChild("Torso")

local joints = {
	Neck = Torso:WaitForChild("Neck") :: Motor6D,
	RS = Torso:WaitForChild("Right Shoulder") :: Motor6D,
	LS = Torso:WaitForChild("Left Shoulder") :: Motor6D,
}


------ Re-define character instances on respawn
function onCharacterAdded(char)
	Character = char
	Humanoid = Character:WaitForChild("Humanoid")
	HumanoidRootPart = Character:WaitForChild("HumanoidRootPart")
	
	Head = Character:WaitForChild("Head")
	Torso = Character:WaitForChild("Torso")
	
	joints = {
		Neck = Torso:WaitForChild("Neck") :: Motor6D,
		RS = Torso:WaitForChild("Right Shoulder") :: Motor6D,
		LS = Torso:WaitForChild("Left Shoulder") :: Motor6D,
	}
end

Player.CharacterAdded:Connect(onCharacterAdded)


------ Gui
local ThumbstickRegion : Frame = script:FindFirstChild("ThumbstickRegion")


-------------------------- Bindables
local RSBindablesF = ReplicatedStorage:WaitForChild("Bindables")
local SystemBindablesF = RSBindablesF:WaitForChild("PerspectiveSystem")

local PointRE : RemoteEvent = SystemBindablesF:WaitForChild("Point")



-------------------------- Constants
------ Camera
local DEFAULT_UPDATE_SPEED = 0.25
local PERSPECTIVE_CHANGE_COOLDOWN = 0.5

local FIRST_PERSON_CAMERA_DISTS = {
	MIN = 0.25,
	ACTIVATION = 2.5,
}

------ Mouse
local FIRST_PERSON_MOUSE_ICON_ID = "rbxassetid://129460660211496" -- DOT: 8330568837 (TODO: Use later when I add directional pointed interaction)
local THIRD_PERSON_MOUSE_ICON_ID = ""


------ Character
local HUMANOID_CAMERA_OFFSETS = {
	
	-- Actions
	FIRST_PERSON_NECK_REACH_Y = Vector3.new(0, 0, -0.85),
	
	-- First person
	FIRST_PERSON_IDLE = Vector3.new(0, 0, -0.45),
	FIRST_PERSON_WALKING = Vector3.new(0, -0.1, -0.4),
	FIRST_PERSON_SPRINTING = Vector3.new(0, -0.15, -0.6),
	
	-- Third person
	THIRD_PERSON = Vector3.new(0, 0, 0),
}

local TRANSPARENCY_MODS = {
	FIRST_PERSON = {
		["Head"] = 1,
		["Torso"] = 0,
		["Left Arm"] = 0,
		["Right Arm"] = 0,
		["Left Leg"] = 0,
		["Right Leg"] = 0,
	},
	
	THIRD_PERSON = {
		["Head"] = 0,
		["Torso"] = 0,
		["Left Arm"] = 0,
		["Right Arm"] = 0,
		["Left Leg"] = 0,
		["Right Leg"] = 0,
	},
}


-------------------------- Status
------ Math
local updateSpeed = DEFAULT_UPDATE_SPEED


------ Perspective & Input
local isFirstPerson = false
local isChangingPOV = false

local isZooming = false
local zoomDirection = 0 -- NOTE: 1 = zoom in, -1 = zoom out


------ Character
local isMoving = false
local MovementSpeed = 0


---------------------------------------------------- Functions
-------------------------- Boilerplate

-- Loop through the given mod table and set the transparency of the character parts listed
function setTransparencyMods(modArray : {})
	
	-- Loop through the mod table
	for name, mod in modArray do
		local part = Character:FindFirstChild(name)
		if part then
			part.LocalTransparencyModifier = mod
		end
	end
end


-- Calculate the distance from the head and the camera
function getCameraDistance() : number
	return ((Head.Position + Humanoid.CameraOffset) - Camera.CFrame.Position).magnitude
end


--[[ Interpolates the specified joint and applies an additional offset if provided.
local function LerpJointFP(Joint : Motor6D, PrimaryOffset : CFrame, AdditionalOffset : CFrame, Alpha : number) : nil
	Joint.C0 = Joint.C0:lerp(((Camera.CFrame * PrimaryOffset):toObjectSpace(Character.Torso.CFrame):inverse() * AdditionalOffset), Alpha)
end]]



------ Gui

-- Check if a touch position is inside a gui object
local function isPointInGui(point: Vector2, guiObject: GuiObject): boolean
	if not guiObject or not guiObject.Visible then
		return false
	end

	local pos = guiObject.AbsolutePosition
	local size = guiObject.AbsoluteSize

	return point.X >= pos.X and point.X <= (pos.X + size.X)
		and point.Y >= pos.Y and point.Y <= (pos.Y + size.Y)
end


-- Get the current thumbstick frame and joystick
local function getThumbstick(): GuiObject?
	
	------ Get touch gui
	local TouchGui = PlayerGui:FindFirstChild("TouchGui")
	local ControlFrame = TouchGui and TouchGui:FindFirstChild("TouchControlFrame")
	if not ControlFrame then return nil end
	
	
	------ Get thumbstick frame and joystick
	local ThumbstickFrame = ControlFrame:FindFirstChild("DynamicThumbstickFrame") 
		or ControlFrame:FindFirstChild("ThumbstickRegion") 
		or ThumbstickRegion:Clone()
	
	ThumbstickFrame.Parent = ControlFrame
	
	
	local Joystick = ThumbstickFrame and ThumbstickFrame:FindFirstChild("ThumbstickEnd")
		or ThumbstickFrame and ThumbstickFrame:FindFirstChild("StickImage")


	------ Return the thumbstick frame and joystick
	return ThumbstickFrame, Joystick
end



-------------------------- State checks

------ Input

-- Check for zooming on mouse
function checkScrollWheel(input : InputObject, gameProcessedEvent : boolean)
	
	if gameProcessedEvent then return end
	
	local isMouseWheel = input.UserInputType == Enum.UserInputType.MouseWheel
	
	if isMouseWheel then
		isZooming = input.Position.Z ~= 0
		zoomDirection = math.clamp(input.Position.Z * 1000, -1, 1)
		task.wait(0.03)
		isZooming = false
		zoomDirection = 0
	end
end

-- Check for zooming on touch screen
function checkTouchPinch(touchPositions : {}, scale : number, velocity : number, state : Enum.UserInputState, gameProcessedEvent : boolean)
	
	if gameProcessedEvent then return end
	
	
	------ Check for thumbstick bounds
	local ThumbstickFrame : Frame, Joystick : ImageLabel = getThumbstick()
	
	if ThumbstickFrame or Joystick then
		for _, pos in touchPositions do
			if isPointInGui(pos, ThumbstickFrame) or isPointInGui(pos, Joystick) then
				return
			end
		end
	end
	
	
	------ Zoom logic!
	if state == Enum.UserInputState.Change then
		isZooming = scale ~= 1
		zoomDirection = math.clamp((scale - 1) * 1000, -1, 1)
		task.wait(0.03)
		isZooming = false
		zoomDirection = 0
	end
end


UserInputService.TouchPinch:Connect(checkTouchPinch)
UserInputService.InputChanged:Connect(checkScrollWheel)



------ Character

-- Get character state
function getCharacterState()
	
	------ Humanoid
	isMoving = Humanoid.MoveDirection.Magnitude > 0
	MovementSpeed = Humanoid.WalkSpeed
end

Humanoid.Changed:Connect(getCharacterState)


-- Get if a tool is equipped. Returns boolean and the tool
function getToolEquipped() : boolean
	
	------ Tool
	local Tool = Character:FindFirstChildOfClass("Tool")
	
	return Tool ~= nil, Tool
end


-------------------------- Camera State Machine

-- Get the current camera state and set values accordingly
function setCameraState(): boolean
	
	------ Get Camera 
	local cameraCF = Camera.CFrame
	local camToOrienX, camToOrienY, camToOrienZ = cameraCF:ToOrientation()
	
	------ Get distance from head and camera
	local distance = getCameraDistance()
	local isInFirstPersonDist = distance <= FIRST_PERSON_CAMERA_DISTS.MIN
	local isActivateFirstPerson = distance <= FIRST_PERSON_CAMERA_DISTS.ACTIVATION and isZooming
	
	
	------ Flash-zoom the camera if it is changing POVs
	-- NOTE: the major isFirstPerson state only changes in THIS function block
	task.spawn(function()
		
		if isChangingPOV or not isZooming then return end
		
		------ Change camera state if it is different from the current state
		-- If camera but state is in first person
		if zoomDirection < 0 and Player:GetAttribute("IsFirstPerson") then	
			isChangingPOV = true
			isFirstPerson = false
			
			Player.CameraMinZoomDistance = FIRST_PERSON_CAMERA_DISTS.ACTIVATION + 1
			task.wait(PERSPECTIVE_CHANGE_COOLDOWN)
			Player.CameraMinZoomDistance = 0.5
			
		-- If camera is close enough to be in first person but state is not in first person
		elseif isActivateFirstPerson and zoomDirection > 0 and not Player:GetAttribute("IsFirstPerson") then 
			isChangingPOV = true
			isFirstPerson = true
			
			Player.CameraMode = Enum.CameraMode.LockFirstPerson
			task.wait(PERSPECTIVE_CHANGE_COOLDOWN)
			Player.CameraMode = Enum.CameraMode.Classic
			
		end
		
		isChangingPOV = false
	end)
	
	
	------ State logic
	Player:SetAttribute("IsFirstPerson", isFirstPerson) -- Using activated value will prevent sputtering due to values being too close
	
	if isFirstPerson then
		Humanoid.CameraOffset = Humanoid.CameraOffset:Lerp(
			HUMANOID_CAMERA_OFFSETS.FIRST_PERSON_IDLE + (HUMANOID_CAMERA_OFFSETS.FIRST_PERSON_NECK_REACH_Y * (math.deg(camToOrienX) / -80)) 
			+ if isMoving and MovementSpeed <= StarterPlayer.CharacterWalkSpeed + 1 then -- Walking
				HUMANOID_CAMERA_OFFSETS.FIRST_PERSON_WALKING 
			  elseif isMoving and MovementSpeed > StarterPlayer.CharacterWalkSpeed + 1 then -- Sprinting
				HUMANOID_CAMERA_OFFSETS.FIRST_PERSON_SPRINTING 
			  else -- Idle
				Vector3.new(0, 0, 0), 
			DEFAULT_UPDATE_SPEED / 2)
		
		Mouse.Icon = FIRST_PERSON_MOUSE_ICON_ID
		setTransparencyMods(TRANSPARENCY_MODS.FIRST_PERSON)
	else
		Humanoid.CameraOffset = HUMANOID_CAMERA_OFFSETS.THIRD_PERSON
		Mouse.Icon = THIRD_PERSON_MOUSE_ICON_ID
		setTransparencyMods(TRANSPARENCY_MODS.THIRD_PERSON)
	end
	
	return cameraCF, camToOrienX, camToOrienY, camToOrienZ, isActivateFirstPerson
end




-------------------------- Frame

------ Point Syncing (how other players see your frame)

-- Request to the server a point sync.
function requestPointSync(jointsTable, goalsTable, alphasTable)
	PointRE:FireServer(jointsTable, goalsTable, alphasTable)
end


-- Handle a point sync from the server.
function onPointSync(jointsTable, goalsTable, alphasTable)
	for i, joint : Motor6D in jointsTable do
		joint.C0 = joint.C0:lerp(goalsTable[i], alphasTable[i])
	end
end

PointRE.OnClientEvent:Connect(onPointSync)




------ Frame!

-- Update on every frame
function onFrame(dt : number)
	
	if Humanoid.Health <= 0 then return end
	

	------ Delta time calculation
	local defaultAlpha = 1 - math.exp(-(DEFAULT_UPDATE_SPEED * 100) * dt)
	local alpha = 1 - math.exp(-math.max(updateSpeed * 100) * dt)
	
	
	------ Check camera state
	local cameraCF : CFrame, 
		camToOrienX : number, 
		camToOrienY : number, 
		camToOrienZ : number, 
		isFirstPerson : boolean 
		= setCameraState()
	
	
	------ Character
	local isToolEquipped, toolEquipped = getToolEquipped()
	
	
	------ Neck
	local neckPitch = math.pi/2 + math.clamp(camToOrienX, math.rad(-55), math.rad(65))
	
	joints.Neck.C0 = joints.Neck.C0:lerp(CFrame.new(0, 1, 0) * CFrame.Angles(neckPitch, -math.pi, 0), alpha / 2)
	requestPointSync(
		{joints.Neck}, 
		{CFrame.new(0, 1, 0) * CFrame.Angles(neckPitch, -math.pi, 0)}, 
		{alpha / 2})
	
	
	------ First person
	if isFirstPerson and (toolEquipped) then
		joints.RS.C0 = joints.RS.C0:lerp((cameraCF * CFrame.new(1, -1, 0)):toObjectSpace(Torso.CFrame):inverse() * CFrame.Angles(0, math.pi/2, 0), alpha)
		joints.LS.C0 = joints.LS.C0:lerp((cameraCF * CFrame.new(-1, -1, 0)):toObjectSpace(Torso.CFrame):inverse() * CFrame.Angles(0, -math.pi/2, 0), alpha)
		
	------ Third person	
	else
		joints.RS.C0 = CFrame.new(1, 0.5, 0) * CFrame.Angles(0, math.pi/2, 0)
		joints.LS.C0 = CFrame.new(-1, 0.5, 0) * CFrame.Angles(0, -math.pi/2, 0)
	end
end

RunService.RenderStepped:Connect(onFrame)
