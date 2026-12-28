-- Studio only: hands server errors to the on-screen test report (see TestReport.client.luau).
-- Kept apart from Main so it still works when Main itself is what broke.
if not game:GetService("RunService"):IsStudio() then return end
local LogService = game:GetService("LogService")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("FidgetFactory")
local seen, list = {}, {}

local function add(message, kind)
	local bad = kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning and message:find("^%[FidgetFactory%]")
	if message:find("Studio can't reach DataStores", 1, true) then return end -- normal until API access is switched on
	if not bad or seen[message] or #list >= 5 then return end
	seen[message] = true
	table.insert(list, "Server: " .. message:sub(1, 220))
	shared:SetAttribute("TestErrors", table.concat(list, "\n"))
end
LogService.MessageOut:Connect(add)
for _, entry in LogService:GetLogHistory() do add(entry.message, entry.messageType) end
