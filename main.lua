-- Services
local uis = game:GetService("UserInputService")
local players = game:GetService("Players")
local localplayer = players.LocalPlayer
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Modules & Remotes
local EmoteModule = require(ReplicatedStorage.Systems.EmoteSystem.Modules.EmotesData)
local remoteevent = ReplicatedStorage.Systems.EmoteSystem.Remotes.EmoteEvent

local emotesFrameData = {

	Pages = {

		minimumPages = 1,
		maximumPages = 3

	}

}

-- GUI
local mainEmoteFrame = script.Parent
local isEmoting = false
local debounce = false
local currentStopEmote = nil
local currentTrack = nil

-- -------------------------
-- Page system
-- -------------------------
local function setupPageSystem()
	local tipFolder = mainEmoteFrame:WaitForChild("tip")
	local slotsFolder = tipFolder:WaitForChild("slots")
	local leftButton = tipFolder:WaitForChild("left")
	local rightButton = tipFolder:WaitForChild("right")
	local pageText = tipFolder:WaitForChild("page")

	local currentPage = emotesFrameData.Pages.minimumPages

	local function updatePage(pageNumber : number)

		currentPage = pageNumber
		pageText.Text = tostring(pageNumber)

		for i = emotesFrameData.Pages.minimumPages, emotesFrameData.Pages.maximumPages do

			local slots = slotsFolder:FindFirstChild("slots" .. i)

			if slots then 
				slots.Visible = (i == pageNumber)
			end

		end

		leftButton.Visible = pageNumber > emotesFrameData.Pages.minimumPages
		rightButton.Visible = pageNumber < emotesFrameData.Pages.maximumPages

	end

	leftButton.MouseButton1Click:Connect(function()

		if currentPage > emotesFrameData.Pages.minimumPages then

			updatePage(currentPage - 1)

		end

	end)

	rightButton.MouseButton1Click:Connect(function()

		if currentPage < emotesFrameData.Pages.maximumPages then

			updatePage(currentPage + 1)

		else

			updatePage(1)

		end

	end)

	updatePage(1)

end

-- -------------------------
-- Mute/unmute other emotes
-- -------------------------
local function muteOtherEmotes(isMuting)

	for _, player in ipairs(players:GetPlayers()) do

		if player ~= localplayer and player.Character then

			local humanoidRootPart = player.Character:FindFirstChild("HumanoidRootPart")

			if not humanoidRootPart then
				return
			end

			local sound = humanoidRootPart:FindFirstChild("emotesong")

			if not sound or not sound:IsA("Sound") then
				return
			end

			sound.Volume = isMuting and 0 or (sound:GetAttribute("OriginalVolume") or 0.5)

		end

	end

end

-- -------------------------
-- GUI toggle
-- -------------------------
local function toggleEmotesUI()

	if debounce then 
		return 
	end

	debounce = true

	local dropshadow = mainEmoteFrame:FindFirstChild("dropshadow")
	local dropshadow2 = mainEmoteFrame.tip:FindFirstChild("Shadow")

	if not mainEmoteFrame.Visible then
		if script:FindFirstChild("open") then script.open:Play() end
		if dropshadow then TweenService:Create(dropshadow, TweenInfo.new(0.4), {ImageTransparency=0}):Play() end
		if dropshadow2 then TweenService:Create(dropshadow2, TweenInfo.new(0.4), {ImageTransparency=0}):Play() end
		mainEmoteFrame.Visible = true
	else
		if script:FindFirstChild("close") then script.close:Play() end
		if dropshadow then TweenService:Create(dropshadow, TweenInfo.new(0.3), {ImageTransparency=0.5}):Play() end
		if dropshadow2 then TweenService:Create(dropshadow2, TweenInfo.new(0.4), {ImageTransparency=0.5}):Play() end
		task.wait(0.2)
		mainEmoteFrame.Visible = false
	end

	task.delay(0.3, function() debounce = false end)
end

-- -------------------------
-- Stop emote
-- -------------------------
local function stopEmote()
	if not isEmoting then return end
	isEmoting = false

	if currentTrack then
		currentTrack:Stop()
		currentTrack = nil
	end

	remoteevent:FireServer("stop")
	muteOtherEmotes(false)

	localplayer.CameraMaxZoomDistance = game.StarterPlayer.CameraMaxZoomDistance
	localplayer.CameraMinZoomDistance = game.StarterPlayer.CameraMinZoomDistance
end

-- -------------------------
-- Setup emote buttons
-- -------------------------
local function setupEmoteButtons()
	local tipFolder = mainEmoteFrame:WaitForChild("tip")
	local slotsFolder = tipFolder:WaitForChild("slots")
	local titleTemplate = ReplicatedStorage.Systems.EmoteSystem.Essentials.SlotTemplate:FindFirstChild("Title")
	if not titleTemplate then warn("Title template not found") return end

	for _, slotsContainer in pairs(slotsFolder:GetChildren()) do
		if slotsContainer.Name:match("^slots%d+$") then
			-- Extract the page/slot number from the container name (e.g., "slots1" → 1)
			local pageNum = tonumber(slotsContainer.Name:match("%d+"))

			for _, slot in pairs(slotsContainer:GetChildren()) do
				if slot:IsA("Frame") and slot.Name:match("^slot%d+$") then
					local slotNum = tonumber(slot.Name:match("%d+"))
					local emote = nil

					-- Find emote matching BOTH the page (Slot) AND position (SlotsPlace)
					for _, e in ipairs(EmoteModule.List) do
						if e.Slot == pageNum and e.SlotsPlace == slotNum then
							emote = e
							break
						end
					end

					if emote then
						local titleClone = titleTemplate:Clone()
						titleClone.Parent = slot
						local textElement = titleClone:IsA("TextLabel") and titleClone or titleClone:FindFirstChildOfClass("TextLabel")
						if textElement then textElement.Text = emote.Name end
					end

					local button = slot:FindFirstChild("button")
					if button and emote then
						button.MouseButton1Click:Connect(function()
							if isEmoting then return end
							local char = localplayer.Character
							if not char then return end
							local hum = char:FindFirstChild("Humanoid")
							if not hum or hum.Health <= 0 then return end

							isEmoting = true
							localplayer.CameraMaxZoomDistance = 12
							localplayer.CameraMinZoomDistance = 10

							local anim = Instance.new("Animation")
							anim.AnimationId = emote.Animation
							currentTrack = hum:LoadAnimation(anim)
							currentTrack.Looped = emote.ShouldLoop
							currentTrack.TimePosition = emote.TimePosition
							currentTrack:AdjustSpeed(emote.AnimationSpeed)

							-- Wait until the animation is fully loaded
							local MAX_WAIT = 1
							local start = tick()
							while currentTrack.Length == 0 and tick() - start < MAX_WAIT do
								task.wait()
							end

							print("=== Starting Emote ===")
							print("Emote Name:", emote.Name)
							print("Emote.ShouldLoop:", emote.ShouldLoop)
							print("AnimationId:", emote.Animation)
							print("AnimationTrack.Looped:", currentTrack.Looped)
							print("AnimationTrack.Length:", currentTrack.Length)
							print("AnimationTrack.TimePosition:", currentTrack.TimePosition)

							currentTrack:Play()
							if not emote.ShouldLoop then
								task.delay(currentTrack.Length / emote.AnimationSpeed, function()
									if isEmoting then stopEmote() end
								end)
							end

							muteOtherEmotes(true)

							local songData = {
								SoundId = emote.DanceSong or "",
								Volume = 0.5,
								PlaybackSpeed = 1,
								Looped = emote.ShouldLoop
							}
							remoteevent:FireServer("start", songData)
							mainEmoteFrame.Visible = false

							currentStopEmote = function() stopEmote() end

							hum:GetPropertyChangedSignal("Health"):Connect(function()
								if hum.Health <= 0 then stopEmote() end
							end)
						end)
					end
				end
			end
		end
	end
end

-- -------------------------
-- Character emote cancel listeners
-- -------------------------
local function bindEmoteCancelListeners(char)
	local hum = char:WaitForChild("Humanoid")

	hum.Running:Connect(function(speed)
		-- Only stop if emote is looping (like dances), allow short non-looping emotes to finish
		if isEmoting and speed > 0.1 and currentTrack and currentTrack.Looped then
			stopEmote()
		end
	end)

	hum.StateChanged:Connect(function(_, newState)
		if isEmoting and newState == Enum.HumanoidStateType.Jumping and currentTrack and currentTrack.Looped then
			stopEmote()
		end
	end)
end


-- -------------------------
-- Keyboard / mobile input
-- -------------------------
uis.InputBegan:Connect(function(input, isTyping)
	if isTyping then return end
	if input.KeyCode == Enum.KeyCode.G then toggleEmotesUI()
	elseif isEmoting and input.KeyCode == Enum.KeyCode.Tab then stopEmote() end
end)

local mobileframe = script.Parent.Parent:FindFirstChild("mobile")
if mobileframe and uis.TouchEnabled then
	mobileframe.Visible = true
	local mobilebutton = mobileframe:FindFirstChild("emote")
	if mobilebutton then
		mobilebutton.MouseButton1Click:Connect(toggleEmotesUI)
	end
end

-- -------------------------
-- Character handling
-- -------------------------
if localplayer.Character then bindEmoteCancelListeners(localplayer.Character) end
localplayer.CharacterAdded:Connect(bindEmoteCancelListeners)

-- -------------------------
-- Initialize
-- -------------------------
setupPageSystem()
setupEmoteButtons()
