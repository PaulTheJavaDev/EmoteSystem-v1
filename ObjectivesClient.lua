local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

local remotes = ReplicatedStorage:WaitForChild("Systems").ObjectivesSystem.Remotes
local AddNewObjectiveEvent = remotes:WaitForChild("AddNewObjective")

local AddNewSelectiveIdObjectiveEvent = remotes:WaitForChild("AddNewSelectiveIdObjective")

local ObjectiveCompletedEvent = remotes:WaitForChild("ObjectiveCompleted")
local ClearObjectivesEvent = remotes:WaitForChild("ClearObjectives")

local objectivesGui = player:WaitForChild("PlayerGui"):WaitForChild("ObjectiveUI") :: ScreenGui
local mainFrame = objectivesGui:WaitForChild("MainFrame") :: ImageLabel
local objectivesContainer = mainFrame:WaitForChild("ObjectivesContainer") :: Frame
local template = ReplicatedStorage.Systems.ObjectivesSystem.ObjectiveUI.ObjectiveExample

local ObjectivesData = require(ReplicatedStorage.Systems.ObjectivesSystem.ObjectivesData.Objectives)

local playerObjectives = {}
local prompts = {}
local isUpdatingUI = false

local function clearAllUI()
	for _, child in ipairs(objectivesContainer:GetChildren()) do
		if child:IsA("Frame") or child:IsA("ImageLabel") and child.Name ~= "UIListLayout" then
			child:Destroy()
		end
	end
end

local function removeObjectiveUI(objId)
	for _, child in ipairs(objectivesContainer:GetChildren()) do
		if child.Name == objId then
			child:Destroy()
			break
		end
	end
end

local function findObjectivePart(objId)
	local roundActivityMap = workspace:FindFirstChild("RoundActivity")
	if not roundActivityMap then return nil end

	local mapFolder = roundActivityMap:FindFirstChild("Map")
	if not mapFolder then return nil end

	for _, mapClone in ipairs(mapFolder:GetChildren()) do
		if mapClone:IsA("Folder") then
			local objectivesFolder = mapClone:FindFirstChild("Objectives")
			if objectivesFolder then
				local objPart = objectivesFolder:FindFirstChild(objId)
				if objPart and objPart:IsA("BasePart") then
					return objPart
				end
			end
		end
	end
	return nil
end

local function updateObjectivesUI()
	if isUpdatingUI then return end
	isUpdatingUI = true
	clearAllUI()

	for _, obj in ipairs(playerObjectives) do
		local clone = template:Clone()
		clone.Name = obj.id
		clone.Title.Text = obj.title
		clone.Description.Text = obj.description
		clone.Rewards.Text = obj.rewards or "No Rewards"
		clone.Parent = objectivesContainer
	end

	isUpdatingUI = false
end

local function createPromptsForPlayer()
	for _, p in ipairs(prompts) do
		if p and p.Parent then
			p:Destroy()
		end
	end
	prompts = {}

	for _, obj in ipairs(playerObjectives) do
		local objPart = findObjectivePart(obj.id)
		if not objPart then continue end

		local oldPrompt = objPart:FindFirstChildOfClass("ProximityPrompt")
		if oldPrompt then oldPrompt:Destroy() end

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = obj.title
		prompt.ObjectText = ""
		prompt.HoldDuration = obj.timeToCompleteTask or 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = objPart
		table.insert(prompts, prompt)

		prompt.Triggered:Connect(function(plr)
			if plr ~= player or obj.completed then return end

			obj.completed = true
			local xp = obj.xpReward.min or obj.xpReward
			local cash = obj.cashReward.min or obj.cashReward

			removeObjectiveUI(obj.id)

			for i, o in ipairs(playerObjectives) do
				if o.id == obj.id then
					table.remove(playerObjectives, i)
					break
				end
			end

			ObjectiveCompletedEvent:FireServer(obj.id, xp, cash)
		end)
	end
end

local function addObjectives(objectiveList)
	playerObjectives = {}
	clearAllUI()

	for _, p in ipairs(prompts) do
		if p and p.Parent then
			p:Destroy()
		end
	end
	prompts = {}

	for _, obj in ipairs(objectiveList) do
		table.insert(playerObjectives, obj)
	end

	updateObjectivesUI()
	task.wait(0.05)
	createPromptsForPlayer()
end

AddNewObjectiveEvent.OnClientEvent:Connect(function(selectedIds)

	if type(selectedIds) ~= "table" then
		
		selectedIds = {
			selectedIds
		}
		
	end

	local list = {}

	for _, id in ipairs(selectedIds) do

		-- For example, waterThePlants is getting searched in ObjectivesData
		-- "KILL EVERYONE" is not in that ObjectivesData list
		
		-- Solution: Create a seperate ObjectivesData list for these special objectives
		local data = ObjectivesData[id]

		if data then

			table.insert(list, {
				id = id,
				title = data.title,
				description = data.description,
				timeToCompleteTask = data.timeToCompleteTask or 0,
				xpReward = data.xpReward,
				cashReward = data.cashReward,
				rewards = string.format("%d-%d XP | $%d-%d", data.xpReward.min, data.xpReward.max, data.cashReward.min, data.cashReward.max),
				completed = false
			})
		else
			print("Objective not found: " .. id .. " using default")
			table.insert(list, {
				id = id,
				title = id,
				description = "Complete this objective",
				timeToCompleteTask = 0,
				xpReward = {min = 100, max = 100},
				cashReward = {min = 100, max = 100},
				rewards = "100 XP | $100",
				completed = false
			})
		end
	end
	addObjectives(list)
end)

ClearObjectivesEvent.OnClientEvent:Connect(function()
	playerObjectives = {}
	clearAllUI()
	for _, prompt in ipairs(prompts) do
		if prompt and prompt.Parent then
			prompt:Destroy()
		end
	end
	prompts = {}
end)

ObjectiveCompletedEvent.OnClientEvent:Connect(function(objectiveId, xp, cash)
end)
