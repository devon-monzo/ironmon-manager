-- Ironmon Tracker extension: keeps a line about every run in "Run History.csv" (in the tracker folder).
-- The line is written when New Run has made the next game. Start-Ironmon.ps1 installs this; the Ironmon Manager shows the stats.
local function RunHistory()
	local self = {}
	self.version = "1.0"
	self.name = "Run History"
	self.author = "Ironmon Kit"
	self.description = "Saves the Pokemon, level, badges and ending of every run, for the stats in the Ironmon Manager."

	local COLUMNS = { "Date", "Profile", "Run", "Result", "Pokemon", "Level", "Badges", "Trainers", "Location", "BeatenBy", "Team", "Minutes" }
	local run = {}          -- what is known about the current run, by column name
	local tracking = false  -- false if the loaded game isn't the active profile's
	local over = false      -- the run was lost or won: keep it as it was at that moment
	local foe = nil         -- who the current or last battle was against
	local savedKey = nil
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
		file:close()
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
		if isNew then file:write(table.concat(COLUMNS, ","), "\n") end
		local values = {}
		for i, c in ipairs(COLUMNS) do values[i] = '"' .. tostring(run[c] or ""):gsub('"', '""') .. '"' end
		file:write(table.concat(values, ","), "\n")
		file:close()
		os.remove(currentRunFile())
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
			over, run.Result, run.BeatenBy = false, nil, nil
		end

		if fighting then
			local enemy = TrackerAPI.getEnemyPokemon()
			if enemy and PokemonData.isValid(enemy.pokemonID) then
				local who = "Wild"
				if not Battle.isWildEncounter then
					local trainer = TrackerAPI.getTrainerGameData() or {}
					who = ((trainer.trainerClass or "") .. " " .. (trainer.trainerName or "")):match("^%s*(.-)%s*$")
				end
				foe = string.format("%s: %s Lv.%d", who, pokemonName(enemy.pokemonID), enemy.level or 0)
			end
		end

		run.Profile, run.Run = profileName(), Main.currentSeed
		run.Pokemon, run.Level = pokemonName(lead.pokemonID), lead.level
		local badges, bits = 0, Program.readBadgeBits() or 0
		for i = 0, 7 do badges = badges + Utils.getbits(bits, i, 1) end
		run.Badges = math.max(badges, tonumber(run.Badges) or 0)
		run.Location = RouteData.getRouteOrAreaName(TrackerAPI.getMapId()) or ""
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
			over, run.Result, run.BeatenBy = true, "Lost", foe
		elseif status == GameOverScreen.Statuses.WON then
			over, run.Result = true, "Won"
		end
		-- Counting trainers reads a lot of memory: every 5 seconds is plenty
		if updates % 10 == 0 or over then run.Trainers = trainersBeaten() end
		updates = updates + 1

		local key = table.concat({ run.Pokemon, run.Level, run.Badges, run.Trainers or 0, run.Location, run.Team, run.Result or "" }, "|")
		if key ~= savedKey then saveCurrentRun(); savedKey = key end
	end

	return self
end
return RunHistory
