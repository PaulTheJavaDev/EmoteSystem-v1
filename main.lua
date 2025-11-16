--[[
	Emote System GUI Script
	Handles UI interactions, emote playback, and pagination
]]

-- =====================
-- SERVICES
-- =====================
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

-- =====================
-- CONSTANTS & CONFIG
-- =====================
local CONFIG = {
	Pages = {
		Min = 1,
		Max = 3,
	},
	Tween = {
		Duration = 0.4,
		CloseDuration = 0.3,
	},
	Camera = {
		ZoomMax = 12,
		ZoomMin = 10,
	},
	Input = {
		ToggleEmoteUI = Enum.KeyCode.G,
		StopEmote = Enum.KeyCode.Tab,
	},
	Movement = {
		SpeedThreshold = 0.1,
	},
	Sounds = {
		click = script.click,
		close = script.close,
		hover = script.hover,
		open = script.open
	}
}

-- =====================
-- MODULES & REMOTES
-- =====================
local EmoteModule = require(ReplicatedStorage.Systems.EmoteSystem.Modules.EmotesData)
local EmoteEvent = ReplicatedStorage.Systems.EmoteSystem.Remotes.EmoteEvent

-- =====================
-- LOCAL PLAYER & GUI
-- =====================
local LocalPlayer = Players.LocalPlayer
local MainFrame = script.Parent

-- =====================
-- STATE VARIABLES
-- =====================
local State = {
	IsEmoting = false,
	IsUIDebounced = false,
	CurrentTrack = nil,
}

-- =====================
-- UTILITY FUNCTIONS
-- =====================

--[[
	Finds a child element with error handling
	@param parent: Parent object to search in
	@param childName: Name of child to find
	@param errorMessage: Optional error message if not found
	@return: Child object or nil
]]
local function findChild(parent, childName, errorMessage)
	local child = parent:FindFirstChild(childName)
	if not child and errorMessage then
		warn(errorMessage)
	end
	return child
end

--[[
	Creates a tween with consistent configuration
	@param instance: Object to tween
	@param duration: Tween duration in seconds
	@param properties: Table of properties to tween
	@return: Tween object
]]
local function createTween(instance, duration, properties)
	local tweenInfo = TweenInfo.new(duration)
	return TweenService:Create(instance, tweenInfo, properties)
end

--[[
	Plays a sound from the script if it exists
	@param soundName: Name of the sound child in the script
]]
local function playSound(soundName)
	local sound = findChild(script, soundName)
	if sound then
		sound:Play()
	end
end

-- =====================
-- EMOTE CONTROL
-- =====================

--[[
	Mutes or unmutes emote sounds from other players
	@param shouldMute: Boolean indicating if sounds should be muted
]]
local function muteOtherEmotes(shouldMute)
	for _, player in ipairs(Players:GetPlayers()) do
		if player == LocalPlayer or not player.Character then
			continue
		end

		local humanoidRootPart = findChild(player.Character, "HumanoidRootPart")
		if not humanoidRootPart then
			continue
		end

		local sound = findChild(humanoidRootPart, "emotesong")
		if not sound or not sound:IsA("Sound") then
			continue
		end

		sound.Volume = shouldMute and 0 or (sound:GetAttribute("OriginalVolume") or 0.5)
	end
end

--[[
	Stops the current emote and resets state
]]
local function stopEmote()
	if not State.IsEmoting then
		return
	end

	State.IsEmoting = false

	if State.CurrentTrack then
		State.CurrentTrack:Stop()
		State.CurrentTrack = nil
	end

	EmoteEvent:FireServer("stop")
	muteOtherEmotes(false)

	LocalPlayer.CameraMaxZoomDistance = game.StarterPlayer.CameraMaxZoomDistance
	LocalPlayer.CameraMinZoomDistance = game.StarterPlayer.CameraMinZoomDistance
end

--[[
	Plays an emote animation
	@param emote: Emote configuration table
]]
local function playEmote(emote)
	if State.IsEmoting then
		return
	end

	local char = LocalPlayer.Character
	if not char then
		return
	end

	local humanoid = findChild(char, "Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	State.IsEmoting = true
	LocalPlayer.CameraMaxZoomDistance = CONFIG.Camera.ZoomMax
	LocalPlayer.CameraMinZoomDistance = CONFIG.Camera.ZoomMin

	-- Load animation
	local animation = Instance.new("Animation")
	animation.AnimationId = emote.Animation
	State.CurrentTrack = humanoid:LoadAnimation(animation)
	State.CurrentTrack.Looped = emote.ShouldLoop
	State.CurrentTrack.TimePosition = emote.TimePosition
	State.CurrentTrack:AdjustSpeed(emote.AnimationSpeed)

	-- Wait for animation to load
	local startTime = tick()
	while State.CurrentTrack.Length == 0 and tick() - startTime < 1 do
		task.wait()
	end

	-- Debug info
	print("=== Starting Emote ===")
	print("Name:", emote.Name)
	print("Loop:", emote.ShouldLoop)
	print("Animation ID:", emote.Animation)
	print("Track Length:", State.CurrentTrack.Length)

	-- Play animation
	State.CurrentTrack:Play()

	-- Stop non-looping emotes automatically
	if not emote.ShouldLoop then
		task.delay(State.CurrentTrack.Length / emote.AnimationSpeed, function()
			if State.IsEmoting then
				stopEmote()
			end
		end)
	end

	-- Mute other players' emotes
	muteOtherEmotes(true)

	-- Send to server
	local songData = {
		SoundId = emote.DanceSong or "",
		Volume = 0.5,
		PlaybackSpeed = 1,
		Looped = emote.ShouldLoop,
	}
	EmoteEvent:FireServer("start", songData)
	MainFrame.Visible = false

	-- Stop emote when humanoid dies
	humanoid:GetPropertyChangedSignal("Health"):Connect(function()
		if humanoid.Health <= 0 then
			stopEmote()
		end
	end)
end

-- =====================
-- UI MANAGEMENT
-- =====================

--[[
	Toggles the emote UI visibility with animations
]]
local function toggleEmotesUI()
	if State.IsUIDebounced then
		return
	end

	State.IsUIDebounced = true

	local dropshadow2 = findChild(MainFrame.tip, "Shadow")
	local targetTransparency = MainFrame.Visible and 0.5 or 0
	local targetDuration = MainFrame.Visible and CONFIG.Tween.CloseDuration or CONFIG.Tween.Duration

	if not MainFrame.Visible then
		playSound("open")
	else
		playSound("close")
	end

	-- Tween drop shadows
	if dropshadow2 then
		createTween(dropshadow2, targetDuration, { ImageTransparency = targetTransparency }):Play()
	end

	-- Toggle visibility
	if not MainFrame.Visible then
		MainFrame.Visible = true
	else
		task.wait(0.2)
		MainFrame.Visible = false
	end

	task.delay(0.3, function()
		State.IsUIDebounced = false
	end)
end

-- =====================
-- PAGE SYSTEM
-- =====================

--[[
	Sets up the pagination system for emote pages
]]
local function setupPageSystem()
	local tipFolder = MainFrame:WaitForChild("tip")
	local slotsFolder = tipFolder:WaitForChild("slots")
	local leftButton = tipFolder:WaitForChild("left")
	local rightButton = tipFolder:WaitForChild("right")
	local pageText = tipFolder:WaitForChild("page")

	local currentPage = CONFIG.Pages.Min

	--[[
		Updates the visible page and button states
		@param pageNumber: The page to display
	]]
	local function updatePage(pageNumber)
		currentPage = pageNumber
		pageText.Text = tostring(pageNumber)

		-- Update slot visibility
		for i = CONFIG.Pages.Min, CONFIG.Pages.Max do
			local slots = findChild(slotsFolder, "slots" .. i)
			if slots then
				slots.Visible = (i == pageNumber)
			end
		end

		-- Update button visibility
		leftButton.Visible = pageNumber > CONFIG.Pages.Min
		rightButton.Visible = pageNumber < CONFIG.Pages.Max
	end

	-- Left button
	leftButton.MouseButton1Click:Connect(function()
		if currentPage > CONFIG.Pages.Min then
			updatePage(currentPage - 1)
		end
	end)

	-- Right button
	rightButton.MouseButton1Click:Connect(function()
		if currentPage < CONFIG.Pages.Max then
			updatePage(currentPage + 1)
		else
			updatePage(CONFIG.Pages.Min)
		end
	end)

	updatePage(CONFIG.Pages.Min)
end

-- =====================
-- EMOTE BUTTON SETUP
-- =====================

--[[
	Sets up all emote slot buttons and populates them with emotes from the module
]]
local function setupEmoteButtons()
	local tipFolder = MainFrame:WaitForChild("tip")
	local slotsFolder = tipFolder:WaitForChild("slots")
	local titleTemplate = ReplicatedStorage.Systems.EmoteSystem.Essentials.SlotTemplate:FindFirstChild("Title")

	for _, slotsContainer in pairs(slotsFolder:GetChildren()) do
		
		if not slotsContainer.Name:match("^slots%d+$") then
			continue
		end

		local pageNum = tonumber(slotsContainer.Name:match("%d+"))

		for _, slot in pairs(slotsContainer:GetChildren()) do
			
			if not (slot:IsA("Frame") and slot.Name:match("^slot%d+$")) then
				continue
			end

			local slotNum = tonumber(slot.Name:match("%d+"))

			-- Find emote for this slot
			local emote = nil
			for _, e in ipairs(EmoteModule.List) do
				if e.Slot == pageNum and e.SlotsPlace == slotNum then
					emote = e
					break
				end
			end

			-- Add title if emote exists
			if emote then
				local titleClone = titleTemplate:Clone()
				titleClone.Parent = slot
				local textElement = titleClone:IsA("TextLabel") and titleClone or titleClone:FindFirstChildOfClass("TextLabel")
				if textElement then
					textElement.Text = emote.Name
				end
			end

			-- Setup button click
			local button = findChild(slot, "button") :: ImageButton
			if button and emote then
				
				button.MouseButton1Click:Connect(function()
					
					playEmote(emote)
					
				end)
				
				button.MouseEnter:Connect(function()
					
					CONFIG.Sounds.hover:Play()
					
				end)
				
			end
		end
	end
end

-- =====================
-- CHARACTER HANDLING
-- =====================

--[[
	Binds listeners to stop emotes when the character moves or jumps
	@param character: The character to bind listeners to
]]
local function bindEmoteCancelListeners(character)
	local humanoid = character:WaitForChild("Humanoid")

	-- Stop emote when moving
	humanoid.Running:Connect(function(speed)
		if State.IsEmoting and speed > CONFIG.Movement.SpeedThreshold and State.CurrentTrack and State.CurrentTrack.Looped then
			stopEmote()
		end
	end)

	-- Stop emote when jumping
	humanoid.StateChanged:Connect(function(_, newState)
		if State.IsEmoting and newState == Enum.HumanoidStateType.Jumping and State.CurrentTrack and State.CurrentTrack.Looped then
			stopEmote()
		end
	end)
end

-- =====================
-- INPUT HANDLING
-- =====================

--[[
	Sets up keyboard input listeners
]]
local function setupKeyboardInput()
	UserInputService.InputBegan:Connect(function(input, isTyping)
		if isTyping then
			return
		end

		if input.KeyCode == CONFIG.Input.ToggleEmoteUI then
			toggleEmotesUI()
		elseif input.KeyCode == CONFIG.Input.StopEmote and State.IsEmoting then
			stopEmote()
		end
	end)
end

--[[
	Sets up mobile touch input
]]
local function setupMobileInput()
	if not UserInputService.TouchEnabled then
		return
	end

	local mobileFrame = findChild(script.Parent.Parent, "mobile")
	if not mobileFrame then
		return
	end

	mobileFrame.Visible = true

	local mobileButton = findChild(mobileFrame, "emote")
	if mobileButton then
		mobileButton.MouseButton1Click:Connect(toggleEmotesUI)
		print("Mobile emote button initialized")
	end
end

-- =====================
-- INITIALIZATION
-- =====================

setupPageSystem()
setupEmoteButtons()
setupKeyboardInput()
setupMobileInput()

-- Bind character listeners
if LocalPlayer.Character then
	bindEmoteCancelListeners(LocalPlayer.Character)
end
LocalPlayer.CharacterAdded:Connect(bindEmoteCancelListeners)
