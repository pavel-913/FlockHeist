--!nonstrict
-- FeedService: the event feed (Config.Feed; how to add a line: docs/02 Build/How to/Add a feed line.md).
--   line(text)          a plain server-written line (raids and rare banks when off, world events, pecks, the crown)
--   post(event, fields) a funny line: one of Config.Feed.Lines[event] at random, {A} {B} {food} {rarity} filled from
--                       `fields`. Names are display or bot names only; nothing a player typed. Silent while off.
-- On, lines leave at most one every GapSeconds; past QueueMax waiting, the oldest is dropped. Off, line() sends at
-- once, as the feed did before.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local FeedService = {}

local remote: RemoteEvent? = nil
local queue: { string } = {}

-- Fills {A}, {B}, {food}, {rarity}. A table replacement in gsub is literal, so a "%" in a name is safe.
function FeedService.format(template: string, fields: { [string]: string }): string
	return (string.gsub(template, "{(%w+)}", fields))
end

function FeedService.line(text: string)
	if not Config.Feed.Enabled then
		if remote then
			remote:FireAllClients(text)
		end
		return
	end
	table.insert(queue, text)
	while #queue > Config.Feed.QueueMax do
		table.remove(queue, 1) -- the oldest goes
	end
end

-- Returns false when the feed is off (the caller may send its old plain line instead).
function FeedService.post(event: string, fields: { [string]: string }): boolean
	local lines = Config.Feed.Enabled and Config.Feed.Lines[event]
	if not lines then
		return false
	end
	FeedService.line(FeedService.format(lines[math.random(#lines)], fields))
	return true
end

function FeedService.init(feedRemote: RemoteEvent)
	remote = feedRemote
	task.spawn(function()
		while true do
			task.wait(Config.Feed.GapSeconds)
			local text = table.remove(queue, 1)
			if text then
				feedRemote:FireAllClients(text)
			end
		end
	end)
end

assert(FeedService.format("{A} burped on {B}", { A = "100%", B = "Kev" }) == "100% burped on Kev", "feed format self-check")

return FeedService
