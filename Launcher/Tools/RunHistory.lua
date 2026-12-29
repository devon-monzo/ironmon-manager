-- Ironmon Tracker extension: keeps a line about every run in "Run History.csv" (in the tracker folder).
-- The line is written when New Run has made the next game. Start-Ironmon.ps1 installs this; the Ironmon Manager shows the stats.
local function RunHistory()
	local self = {}
	self.version = "1.2"
	self.name = "Run History"
	self.author = "Ironmon Kit"
	self.description = "Saves the Pokemon, its stats and moves, the badges and the ending of every run, for the stats in the Ironmon Manager."

	local COLUMNS = { "Date", "Profile", "Run", "Result", "Pokemon", "Level", "Badges", "EliteFour", "Trainers", "Location", "Stage", "BeatenBy", "Dungeons",
		"HP", "Atk", "Def", "SpA", "SpD", "Spe", "Moves", "Team", "Minutes" }
	local run = {}          -- what is known about the current run, by column name
	local tracking = false  -- false if the loaded game isn't the active profile's
	local over = false      -- the run was lost or won: keep it as it was at that moment
	local foe = nil         -- who the current or last battle was against
	local stage = nil       -- "Elite Four 1" to "Elite Four 4" or "Champion" if that is who it was
	local savedKey = nil
	local lastProgress = nil -- the previous reading of the progress, to compare with the next one
	local updates = 0

	local function profileName()
		return FileManager.extractFileNameFromPath(Options.FILES["Settings File"] or "") or ""
	end
	-- Survives closing BizHawk between losing and pressing New Run
	local function currentRunFile() return FileManager.prependDir(profileName() .. " Current Run.txt") end
	local function pokemonName(id) return PokemonData.Pokemon[id] and PokemonData.Pokemon[id].name or "Unknown" end

	local function loadCurrentRun()
		local found = {}
		local file = io.open(currentRunFile(), "r")
		if file then
			for line in file:lines() do
				local key, value = line:match("^(%w+)=([^\r]*)")
				if key then found[key] = value end
			end
			file:close()
		end
		return found.Run == tostring(Main.currentSeed) and found or {}
	end

	local function saveCurrentRun()
		local file = io.open(currentRunFile(), "w")
		if not file then return end
		for _, c in ipairs(COLUMNS) do file:write(c, "=", tostring(run[c] or ""), "\n") end
		file:write("SaveId=", tostring(run.SaveId or ""), "\n")
		file:close()
	end

	-- On BizHawk the tracker turns some names (not all) into Latin-1, for example the e in Pokemon. Make it all UTF-8.
	local function toUtf8(text)
		if utf8.len(text) then return text end
		return (text:gsub("[\128-\255]", function(c) return utf8.char(c:byte()) end))
	end

	local function addToHistory()
		run.Date = os.date("%Y-%m-%d %H:%M")
		run.Profile = profileName()
		run.Run = Main.currentSeed
		if not run.Result or run.Result == "" then run.Result = "Quit" end
		local path = FileManager.prependDir("Run History.csv")
		local isNew = not FileManager.fileExists(path)
		local file = io.open(path, "a")
		if not file then
			print("> Run History: couldn't save this run. Is Run History.csv open in another program?")
			return
		end
		if isNew then file:write("\239\187\191", table.concat(COLUMNS, ","), "\n") end
		local values = {}
		for i, c in ipairs(COLUMNS) do values[i] = '"' .. toUtf8(tostring(run[c] or "")):gsub('"', '""') .. '"' end
		file:write(table.concat(values, ","), "\n")
		file:close()
		os.remove(currentRunFile())
	end

	-- The Elite Four in order, then the champion, as lists of trainer ids
	local function league()
		local names = { "Sidney", "Phoebe", "Glacia", "Drake", GameSettings.game == 2 and "Wallace" or "Steven" }
		if GameSettings.game == 3 or GameSettings.game == 5 then names = { "Lorelei", "Bruno", "Agatha", "Lance", "Champion" } end
		local trainers, list = TrainerData.getCommonTrainers() or {}, {}
		for i, name in ipairs(names) do list[i] = trainers[name] or {} end
		return list
	end

	-- They can only be fought with all 8 badges, and in order
	local function eliteFourBeaten(badges)
		if badges < 8 then return 0 end
		local list = league()
		for i = 1, 4 do
			if not list[i][1] or not Program.hasDefeatedTrainer(list[i][1]) then return i - 1 end
		end
		return 4
	end

	local function badgesWon()
		local badges, bits = 0, Program.readBadgeBits() or 0
		for i = 0, 7 do badges = badges + Utils.getbits(bits, i, 1) end
		return badges
	end

	-- Badges and Elite Four only ever go up, so one bad reading would stay for the whole run. The game moves its save data
	-- around in memory (at battles and doors), so only believe what reads the same twice in a row.
	local function updateProgress()
		local badges = badgesWon()
		local eliteFour = eliteFourBeaten(badges)
		local saveId = tostring(Memory.readdword(Utils.getSaveBlock2Addr() + 0xA)) -- the player's trainer id
		local progress = table.concat({ saveId, badges, eliteFour }, "|")
		local steady = progress == lastProgress
		lastProgress = progress
		if not steady then return end
		-- Another trainer id is another game, such as a save state of an older run: don't mix their progress
		if run.SaveId ~= saveId then run.SaveId, run.Badges, run.EliteFour, run.Dungeons = saveId, nil, nil, nil end
		run.Badges = math.max(badges, tonumber(run.Badges) or 0)
		-- The game forgets who was beaten when you leave the Elite Four, so keep the furthest
		run.EliteFour = math.max(eliteFour, tonumber(run.EliteFour) or 0)
	end

	-- "Rival 1", "Roxanne" and so on, or nil for an ordinary trainer. The randomizer gives everyone a new name every run.
	local function knownAs(trainerId)
		for name, ids in pairs(TrainerData.getCommonTrainers() or {}) do
			for _, id in ipairs(ids) do
				if id == trainerId and name ~= "Tate Liza" then return name end -- also listed as "Tate & Liza"
			end
		end
	end

	local function stageOf(trainerId)
		for i, ids in ipairs(league()) do
			for _, id in ipairs(ids) do
				if id == trainerId then return i == 5 and "Champion" or ("Elite Four " .. i) end
			end
		end
	end

	-- The tracker knows which areas are dungeons in every game (all floors are one area). It counts some gyms too; skip those.
	local function addDungeon(mapId)
		local area = (RouteData.Info[mapId] or {}).area
		if not area or not area.dungeon or area.name:find("Gym") then return end
		local visited = run.Dungeons or ""
		if not ("; " .. visited .. "; "):find("; " .. area.name .. "; ", 1, true) then
			run.Dungeons = visited == "" and area.name or (visited .. "; " .. area.name)
		end
	end

	local function trainersBeaten()
		local n, save = 0, Utils.getSaveBlock1Addr()
		for id in pairs(TrainerData.Trainers or {}) do
			if TrainerData.shouldUseTrainer(id) and Program.hasDefeatedTrainer(id, save) then n = n + 1 end
		end
		return n
	end

	-- The tracker's own rule for this profile. True as soon as the Pokemon faints, a moment before its game over screen
	local function hasLost()
		local conditions = GameOverScreen.LossConditions
		return (conditions[Options["Game Over condition"] or ""] or conditions.LeadPokemonFaints)() == true
	end

	function self.startup()
		local rom = (GameSettings.getRomName() or ""):gsub("_", " ")
		tracking = rom == (profileName() .. " " .. FileManager.PostFixes.AUTORANDOMIZED):gsub("_", " ")
		run = loadCurrentRun()
		over = run.Result == "Lost" or run.Result == "Won"
		-- Kept on Main, because the tracker loads this file again for every new game
		Main.RunHistoryOriginal = Main.RunHistoryOriginal or Main.GenerateNextRom
		Main.GenerateNextRom = function()
			local nextRom = Main.RunHistoryOriginal()
			if nextRom then
				local ok, err = pcall(addToHistory)
				if not ok then print("> Run History: " .. tostring(err)) end
			end
			return nextRom
		end
	end

	function self.unload()
		if Main.RunHistoryOriginal then Main.GenerateNextRom = Main.RunHistoryOriginal end
	end

	-- Twice a second
	function self.afterProgramDataUpdate()
		if not tracking or not Program.isValidMapLocation() then return end
		local lead = TrackerAPI.getPlayerPokemon(1)
		if not lead or not PokemonData.isValid(lead.pokemonID) or (lead.level or 0) == 0 then return end

		local fighting = Battle.inActiveBattle()
		local status = GameOverScreen.status
		if over then
			-- Only a new battle after "continue" or "retry" means the run really goes on
			if run.Result == "Won" or status ~= GameOverScreen.Statuses.STILL_PLAYING or not fighting or hasLost() then return end
			over, run.Result, run.BeatenBy, run.Stage = false, nil, nil, nil
		end

		if fighting then
			local enemy = TrackerAPI.getEnemyPokemon()
			if enemy and PokemonData.isValid(enemy.pokemonID) then
				local who = "Wild"
				stage = nil
				if Battle.isWildEncounter then
					-- The game marks the Lv.2 one you save Birch from (Ruby, Sapphire, Emerald) with BATTLE_TYPE_FIRST_BATTLE (1 << 4)
					if Utils.getbits(Memory.readdword(GameSettings.gBattleTypeFlags), 4, 1) == 1 then who = "First wild encounter (Wild)" end
				else
					local trainer = TrackerAPI.getTrainerGameData() or {}
					local trainerId = TrackerAPI.getOpponentTrainerId()
					stage = stageOf(trainerId)
					who = ((trainer.trainerClass or "") .. " " .. (trainer.trainerName or "")):match("^%s*(.-)%s*$")
					local known = knownAs(trainerId)
					if known then who = string.format("%s (%s)", known, who) end
				end
				foe = string.format("%s: %s Lv.%d", who, pokemonName(enemy.pokemonID), enemy.level or 0)
			end
		end

		run.Profile, run.Run = profileName(), Main.currentSeed
		run.Pokemon, run.Level = pokemonName(lead.pokemonID), lead.level
		updateProgress()
		local stats, moves = lead.stats or {}, {}
		run.HP, run.Atk, run.Def, run.SpA, run.SpD, run.Spe = stats.hp, stats.atk, stats.def, stats.spa, stats.spd, stats.spe
		for _, m in ipairs(lead.moves or {}) do
			if MoveData.isValid(m.id) then moves[#moves + 1] = MoveData.Moves[m.id].name end
		end
		run.Moves = table.concat(moves, "; ")
		run.Location = RouteData.getRouteOrAreaName(TrackerAPI.getMapId()) or ""
		addDungeon(TrackerAPI.getMapId())
		run.Minutes = math.floor((Tracker.Data.playtime or 0) / 60)
		local team = {}
		for i = 2, 6 do
			local p = (Program.GameData.PlayerTeam or {})[i]
			if p and p.isEgg ~= 1 and PokemonData.isValid(p.pokemonID) then
				team[#team + 1] = string.format("%s Lv.%d", pokemonName(p.pokemonID), p.level or 0)
			end
		end
		run.Team = table.concat(team, "; ")

		if status == GameOverScreen.Statuses.LOST or (fighting and hasLost()) then
			over, run.Result, run.BeatenBy, run.Stage = true, "Lost", foe, stage
		elseif status == GameOverScreen.Statuses.WON then
			over, run.Result = true, "Won"
		end
		-- Counting trainers reads a lot of memory: every 5 seconds is plenty
		if updates % 10 == 0 or over then run.Trainers = trainersBeaten() end
		updates = updates + 1

		local key = table.concat({ run.Pokemon, run.Level, run.SaveId or "", run.Badges or 0, run.EliteFour or 0, run.Trainers or 0, run.HP or 0, run.Atk or 0, run.SpA or 0, run.Spe or 0, run.Moves, run.Location, run.Team, run.Result or "" }, "|")
		if key ~= savedKey then saveCurrentRun(); savedKey = key end
	end

	return self
end
return RunHistory
