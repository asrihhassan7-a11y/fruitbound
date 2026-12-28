-- Studio only: a small box that says whether anything went wrong, so one screenshot is enough to
-- fix it. Players never see it. It uses nothing from the game, so it works even if the game doesn't.
if not game:GetService("RunService"):IsStudio() then return end
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local seen, list = {}, {}
local shared = ReplicatedStorage:WaitForChild("FidgetFactory")
local gui = Players.LocalPlayer:WaitForChild("PlayerGui")

local screen = Instance.new("ScreenGui")
screen.Name = "FidgetTestReport"
screen.ResetOnSpawn = false
screen.DisplayOrder = 100
screen.Enabled = false
local box = Instance.new("TextButton")
box.Name = "Report"
box.AnchorPoint = Vector2.new(1, 1)
box.Position = UDim2.new(1, -8, 1, -8)
box.Size = UDim2.fromOffset(430, 0)
box.AutomaticSize = Enum.AutomaticSize.Y
box.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
box.TextColor3 = Color3.new(1, 1, 1)
box.TextSize = 14
box.TextWrapped = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.Font = Enum.Font.SourceSans
box.Parent = screen
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
pad.Parent = box
screen.Parent = gui
box.Activated:Connect(function() screen:Destroy() end)

local function draw()
	if not screen.Parent then return end
	local lines = table.clone(list)
	local server = shared:GetAttribute("TestErrors")
	if server then table.insert(lines, server) end
	local missing = {}
	if not workspace:FindFirstChild("World") then table.insert(missing, "map") end
	if not gui:FindFirstChild("FidgetHud") then table.insert(missing, "buttons") end
	if not Players.LocalPlayer:FindFirstChild("leaderstats") then table.insert(missing, "save data") end
	if #missing > 0 then table.insert(lines, 1, "Missing: " .. table.concat(missing, ", ")) end
	local good = #lines == 0
	box.BackgroundColor3 = good and Color3.fromRGB(25, 90, 45) or Color3.fromRGB(110, 25, 35)
	box.Text = "TEST REPORT (Studio only, click to close)\n" .. (good and "No problems found so far" or table.concat(lines, "\n"))
end

local function add(message, kind)
	local bad = kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning and message:find("^%[FidgetFactory%]")
	if not bad or seen[message] or #list >= 6 then return end
	seen[message] = true
	table.insert(list, "Client: " .. message:sub(1, 220))
	draw()
end
LogService.MessageOut:Connect(add)
for _, entry in LogService:GetLogHistory() do add(entry.message, entry.messageType) end
shared:GetAttributeChangedSignal("TestErrors"):Connect(draw)

task.wait(8) -- loading comes first
screen.Enabled = true
draw()
while screen.Parent do
	task.wait(3)
	draw()
end
