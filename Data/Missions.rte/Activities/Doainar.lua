package.loaded.Constants = nil;
require("Constants");

function DoainarMission:StartActivity(isNewGame)
	self.caveAreaA = SceneMan.Scene:GetArea("Cave Inside A");
	self.caveAreaB = SceneMan.Scene:GetArea("Cave Inside B");
	self.consoleArea = SceneMan.Scene:GetArea("Console");
	self.pitfallArea = SceneMan.Scene:GetArea("Pitfall");

	self.PlayerTeam = Activity.TEAM_1;
	self.CPUTeam = Activity.TEAM_2;

	self.spawnTimer = Timer();
	self.mamaJumpTimer = Timer();
	self.decipherTimer = Timer();

	self.brainHasLanded = {};
	self.brainDead = {};

	if isNewGame then
		self:StartNewGame();
	else
		self:ResumeLoadedGame();
	end
end

function DoainarMission:OnSave()
	--A deleted MO's memory goes to the next MO of its class, so the mother crab is kept by UniqueID and found again here.
	local motherCrab = self.mamaCrabID and MovableMan:FindObjectByUniqueID(self.mamaCrabID);
	motherCrab = motherCrab and _G["To" .. motherCrab.ClassName](motherCrab);
	self:SaveNumber("spawnTimer.ElapsedSimTimeMS", self.spawnTimer.ElapsedSimTimeMS);
	self:SaveNumber("mamaJumpTimer.ElapsedSimTimeMS", self.mamaJumpTimer.ElapsedSimTimeMS);
	self:SaveNumber("decipherTimer.ElapsedSimTimeMS", self.decipherTimer.ElapsedSimTimeMS);

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			self:SaveNumber("brainHasLanded." .. tostring(player), self.brainHasLanded[player] and 1 or 0);
			self:SaveNumber("brainDead." .. tostring(player), self.brainDead[player] and 1 or 0);
		end
	end

	self:SaveNumber("sacDestroyed", self.sacDestroyed and 1 or 0);
	self:SaveNumber("mamaAggressive", self.mamaAggressive and 1 or 0);
	self:SaveNumber("mamaDead", self.mamaDead and 1 or 0);
	self:SaveNumber("passedPitfall", self.passedPitfall and 1 or 0);

	if not self.mamaDead and motherCrab and MovableMan:IsActor(motherCrab) then
		self:SaveNumber("mamaCrab.Status", motherCrab.Status);
	end
end

function DoainarMission:StartNewGame()
	--A deleted MO's memory goes to the next MO of its class, so the egg sac is kept by UniqueID and found again here.
	local eggSac = self.eggSacID and MovableMan:FindObjectByUniqueID(self.eggSacID);
	eggSac = eggSac and _G["To" .. eggSac.ClassName](eggSac);
	local motherCrab = self.mamaCrabID and MovableMan:FindObjectByUniqueID(self.mamaCrabID);
	motherCrab = motherCrab and _G["To" .. motherCrab.ClassName](motherCrab);

	MusicMan:PlayDynamicSong("Generic Battle Music");

	self:SetTeamFunds(math.max(100, self:GetStartingGold()), self.PlayerTeam);

	self.sacDestroyed = false;
	self.mamaAggressive = false;
	self.mamaDead = false;
	self.passedPitfall = false;

	eggSac = CreateAEmitter("Eggsac");
	self.eggSacID = eggSac and eggSac.UniqueID;
	eggSac.Pos = Vector(1274, 315);
	eggSac.Team = self.CPUTeam;
	MovableMan:AddParticle(eggSac);

	motherCrab = CreateACrab("Mega Crab");
	self.mamaCrabID = motherCrab and motherCrab.UniqueID;
	motherCrab.Pos = Vector(1176, 368);
	motherCrab.Team = self.CPUTeam;
	motherCrab.SpriteAnimDuration = motherCrab.SpriteAnimDuration * 10;
	motherCrab.PinStrength = 1;
	MovableMan:AddActor(motherCrab);
	motherCrab.Status = Actor.INACTIVE; -- Note: This must be set after adding the Actor to MovableMan so it doesn't get overwritten by the game.

	--Set all the underground doors to be quiet so that we don't ruin the surprise!
	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor = ToADoor(actor);
			actor.DoorMoveSound.Volume = 0;
			actor.DoorMoveStartSound.Volume = 0;
			actor.DoorMoveEndSound.Volume = 0;
			actor.DoorDirectionChangeSound.Volume = 0;
		end
	end
	
	self:SetupFogOfWar();

	self:SetupHumanPlayerBrains();
end

function DoainarMission:SetupFogOfWar()
	if self:GetFogOfWarEnabled() then
		local fogResolution = 4;
		SceneMan:MakeAllUnseen(Vector(fogResolution, fogResolution), self.PlayerTeam);
		SceneMan:MakeAllUnseen(Vector(fogResolution, fogResolution), self.CPUTeam);

		-- Reveal above ground for everyone.
		for x = 0, SceneMan.SceneWidth - 1, fogResolution do
			local altitude = Vector(0, 0);
			SceneMan:CastTerrainPenetrationRay(Vector(x, 0), Vector(0, SceneMan.Scene.Height), altitude, 50, 0);
			if altitude.Y > 1 then
				SceneMan:RevealUnseenBox(x - 10, 0, fogResolution + 20, altitude.Y + 10, self.PlayerTeam);
				SceneMan:RevealUnseenBox(x - 10, 0, fogResolution + 20, altitude.Y + 10, self.CPUTeam);
			end
		end

		-- Reveal a circle around actors.
		for Act in MovableMan.AddedActors do
			if not IsADoor(Act) then
				for angle = 0, math.pi * 2, 0.05 do
					SceneMan:CastSeeRay(Act.Team, Act.EyePos, Vector(150+FrameMan.PlayerScreenWidth * 0.5, 0):RadRotate(angle), Vector(), 25, fogResolution);
				end
			end
		end
	end
end

function DoainarMission:SetupHumanPlayerBrains()
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		-- Check if we already have a brain assigned
		if self:PlayerActive(player) and self:PlayerHuman(player) and not self:GetPlayerBrain(player) then
			local ship = CreateACRocket("Drop Crate");
			local brain = CreateAHuman("Brain Robot");
			brain:AddInventoryItem(CreateHDFirearm("Assault Rifle"));
			brain.AIMode = Actor.AIMODE_SENTRY;
			ship:AddInventoryItem(brain);
			ship.Pos.X = 50 + player * ship.Radius;
			ship.Vel.X = math.random(8, 12);
			ship.Team = self:GetTeamOfPlayer(player);
			ship:SetControllerMode(Controller.CIM_AI, -1);
			-- Let the spawn into the world, passing ownership
			MovableMan:AddActor(ship);
			-- Set the found brain to be the selected actor at start
			self:SetPlayerBrain(brain, player);
			self:SetViewState(Activity.ACTORSELECT, player);
			CameraMan:SetScroll(self:GetPlayerBrain(player).Pos, player);
			self:SetActorSelectCursor(Vector(3024, 324), player);
			self:SetLandingZone(self:GetPlayerBrain(player).Pos, player);
			-- Set the observation target to the brain, so that if/when it dies, the view flies to it in observation mode
			self:SetObservationTarget(self:GetPlayerBrain(player).Pos, player);
			self.brainHasLanded[player] = false;
			self.brainDead[player] = false;
		end
	end
end

function DoainarMission:ResumeLoadedGame()
	local eggSac = self.eggSacID and MovableMan:FindObjectByUniqueID(self.eggSacID);
	eggSac = eggSac and _G["To" .. eggSac.ClassName](eggSac);
	local motherCrab = self.mamaCrabID and MovableMan:FindObjectByUniqueID(self.mamaCrabID);
	motherCrab = motherCrab and _G["To" .. motherCrab.ClassName](motherCrab);
	self.spawnTimer.ElapsedSimTimeMS = self:LoadNumber("spawnTimer.ElapsedSimTimeMS");
	self.mamaJumpTimer.ElapsedSimTimeMS = self:LoadNumber("mamaJumpTimer.ElapsedSimTimeMS");
	self.decipherTimer.ElapsedSimTimeMS = self:LoadNumber("decipherTimer.ElapsedSimTimeMS");

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			self.brainHasLanded[player] = self:LoadNumber("brainHasLanded." .. tostring(player)) ~= 0;
			self.brainDead[player] = self:LoadNumber("brainDead." .. tostring(player)) ~= 0;
		end
	end

	self.sacDestroyed = self:LoadNumber("sacDestroyed") ~= 0;
	self.mamaAggressive = self:LoadNumber("mamaAggressive") ~= 0;
	self.mamaDead = self:LoadNumber("mamaDead") ~= 0;
	self.passedPitfall = self:LoadNumber("passedPitfall") ~= 0;

	for actor in MovableMan.AddedActors do
		if actor.PresetName == "Mega Crab" then
			motherCrab = ToACrab(actor);
			self.mamaCrabID = motherCrab and motherCrab.UniqueID;
			motherCrab.Status = self:LoadNumber("mamaCrab.Status"); -- Note: This must be handled specially, because inactive status is overwritten when an Actor is added to MovableMan.
			break;
		end
	end

	for particle in MovableMan.AddedParticles do
		if particle.PresetName == "Eggsac" then
			eggSac = ToAEmitter(particle);
			self.eggSacID = eggSac and eggSac.UniqueID;
			break;
		end
	end

	if self.mamaAggressive and not self.mamaDead then
		MusicMan:PlayDynamicSong("Generic Boss Fight Music", "Default", true);
	elseif self.passedPitfall then
		MusicMan:PlayDynamicSong("Generic Battle Music", "Default", true);
	end
end

function DoainarMission:EndActivity()
	-- Temp fix so music doesn't start playing if ending the Activity when changing resolution through the ingame settings.
	if not self:IsPaused() then
		-- Play sad music if no humans are left
		if self:HumanBrainCount() == 0 then
			MusicMan:PlayDynamicSong("Generic Defeat Music", "Default", true);
			MusicMan:PlayDynamicSong("Generic Ambient Music");
		else
			-- But if humans are left, then play happy music!
			MusicMan:PlayDynamicSong("Generic Victory Music", "Default", true);
			MusicMan:PlayDynamicSong("Generic Ambient Music");
		end
	end
end

function DoainarMission:UpdateActivity()
	local eggSac = self.eggSacID and MovableMan:FindObjectByUniqueID(self.eggSacID);
	eggSac = eggSac and _G["To" .. eggSac.ClassName](eggSac);
	--A deleted MO's memory goes to the next MO of its class, so the target is kept by UniqueID and found again here.
	local crabTarget = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);
	crabTarget = crabTarget and _G["To" .. crabTarget.ClassName](crabTarget);
	local motherCrab = self.mamaCrabID and MovableMan:FindObjectByUniqueID(self.mamaCrabID);
	motherCrab = motherCrab and _G["To" .. motherCrab.ClassName](motherCrab);
	-- Clear all objective markers, they get re-added each frame
	self:ClearObjectivePoints();
	if motherCrab and MovableMan:IsActor(motherCrab) then
		if not MovableMan:IsActor(crabTarget) then
			crabTarget = MovableMan:GetClosestTeamActor(self.PlayerTeam, Activity.PLAYER_NONE, motherCrab.Pos, SceneMan.SceneWidth, Vector(), motherCrab);
			self.targetID = crabTarget and crabTarget.UniqueID;
		end
	else
		motherCrab = nil;
		self.mamaCrabID = motherCrab and motherCrab.UniqueID;
	end

	local crabcount = 0;
	local crabsOutside = 0;
	for _, actorCollection in ipairs({MovableMan.AddedActors, MovableMan.Actors}) do
		for actor in actorCollection do
			if actor.PresetName == "Crab" then
				crabcount = crabcount + 1;
				if not motherCrab then
					self:AddObjectivePoint("Kill!", actor.AboveHUDPos, self.PlayerTeam, GameActivity.ARROWDOWN);
				elseif not self.mamaAggressive and not self.caveAreaA:IsInside(actor.Pos) and not self.caveAreaB:IsInside(actor.Pos) then
					self:AddObjectivePoint("Kill!", actor.AboveHUDPos, self.PlayerTeam, GameActivity.ARROWDOWN);
					crabsOutside = crabsOutside + 1;
				end
				if actor.Age < TimerMan.DeltaTimeMS then
					actor.AIMode = math.random() < 0.5 and Actor.AIMODE_BRAINHUNT or Actor.AIMODE_PATROL;
				end
			end
		end
	end

	local playerInsideConsoleArea = 0;
	local invest2obj = 0;
	if not (self.ActivityState == Activity.OVER) then
		-- Iterate through all human players
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if self:PlayerActive(player) and self:PlayerHuman(player) then
				local screen = self:ScreenOfPlayer(player);
				-- The current player's team
				local team = self:GetTeamOfPlayer(player);
				-- Make sure the game is not already ending
				-- Check if any player's brain is dead
				local brain = self:GetPlayerBrain(player);
				if not brain or not MovableMan:IsActor(brain) or not brain:HasObjectInGroup("Brains") then
					self:SetPlayerBrain(nil, player);
					-- Try to find a new unasigned brain this player can use instead, or if his old brain entered a craft
					local newBrain = MovableMan:GetUnassignedBrain(team);
					-- Found new brain actor, assign it and keep on truckin'
					if newBrain and self.brainDead[player] == false then
						self:SetPlayerBrain(newBrain, player);
						self:SwitchToActor(newBrain, player, team);
					else
						FrameMan:SetScreenText("Your brain has been lost!", screen, 333, -1, true);
						self.brainDead[player] = true;
						-- Now see if all brains of self player's team are dead, and if so, end the game
						if not MovableMan:GetFirstBrainActor(team) then
							self.WinnerTeam = self:OtherTeam(team);
							ActivityMan:EndActivity();
						end
					end
				else
					-- Update the observation target to the brain, so that if/when it dies, the view flies to it in observation mode
					self:SetObservationTarget(brain.Pos, player);
				end
				if self.brainDead[player] == false then
					if (-self.spawnTimer:LeftTillSimMS(0) >= 25) then
						--Check if all the outside crabs have died, and if so, enter the "aggression" stage, where all the crabs try to kill you.
						if self.mamaAggressive == false then
							if MovableMan:IsActor(motherCrab) and (crabsOutside == 0 or motherCrab.PinStrength == 0 or motherCrab.Health < motherCrab.MaxHealth) then
								motherCrab.SpriteAnimDuration = motherCrab.SpriteAnimDuration * 0.1;
								self.mamaAggressive = true;

								motherCrab.PinStrength = 0;
								motherCrab.Status = Actor.UNSTABLE;

								crabTarget = MovableMan:GetClosestTeamActor(self.PlayerTeam, Activity.PLAYER_NONE, motherCrab.Pos, SceneMan.SceneWidth, Vector(), motherCrab);
								self.targetID = crabTarget and crabTarget.UniqueID;

								self:ResetMessageTimer(player);
								FrameMan:ClearScreenText(screen);
								FrameMan:SetScreenText("Uh oh, looks like you angered the mother crab!  Kill it before it kills you!", screen, 0, 7500, true);
								MusicMan:PlayDynamicSong("Generic Boss Fight Music", "Default", true);
							end
						end

						if MovableMan:IsActor(brain) and self.brainHasLanded[player] == false then
							self:SwitchToActor(brain, player, team);
							self.brainHasLanded[player] = true;
							self:ResetMessageTimer(player);
							FrameMan:ClearScreenText(screen);
							FrameMan:SetScreenText("Looks like there's a crab den down here.  We'll have to clear them out first.", screen, 0, 7500, true);
						end

						if not motherCrab and self.mamaDead == false and self.mamaAggressive == true then
							self.mamaDead = true;
							self:ResetMessageTimer(player);
							FrameMan:ClearScreenText(screen);
							FrameMan:SetScreenText("That was a close one.  Go finish off their den!", screen, 0, 7500, true);
							MusicMan:PlayDynamicSong("Generic Ambient Music", "Default", true);
						end

						if MovableMan:IsParticle(eggSac) == false and self.sacDestroyed == false then
							self:ResetMessageTimer(player);
							FrameMan:ClearScreenText(screen);
							FrameMan:SetScreenText("Looks like a cave-in happened down here.  Dig through that sand, there might be something under it.", screen, 0, 7500, true);
							self.sacDestroyed = true;
						end

						if MovableMan:IsActor(self:GetControlledActor(player)) then
							if self.pitfallArea:IsInside(self:GetControlledActor(player).Pos) and self.passedPitfall == false then
								self:ResetMessageTimer(player);
								FrameMan:ClearScreenText(screen);
								FrameMan:SetScreenText("What the...?  It's some kind of ancient bunker?  There seems to be a control panel inside, go see what's on it...", screen, 0, 7500, true);
								AudioMan:ClearMusicQueue();
								self.passedPitfall = true;

								for actor in MovableMan.Actors do
									if actor.ClassName == "ADoor" then
										actor = ToADoor(actor);
										actor.DoorMoveSound.Volume = 1;
										actor.DoorMoveStartSound.Volume = 1;
										actor.DoorMoveEndSound.Volume = 1;
										actor.DoorDirectionChangeSound.Volume = 1;
									end
								end
							end
							if self.consoleArea:IsInside(self:GetControlledActor(player).Pos) then
								self:GetControlledActor(player).HUDVisible = false;
								playerInsideConsoleArea = 1;
							else
								self:GetControlledActor(player).HUDVisible = true;
							end
						end

						if self.sacDestroyed == true and self.passedPitfall == false then
							invest2obj = 1;
						end

						if MovableMan:IsActor(brain) and self.passedPitfall == false and playerInsideConsoleArea == 0 then
							self:AddObjectivePoint("Protect!", brain.AboveHUDPos + Vector(0, -8), self.PlayerTeam, GameActivity.ARROWDOWN);
						end
					end
				end
			end
		end
	end

	if self.mamaDead == false and MovableMan:IsActor(motherCrab) and motherCrab.Status ~= Actor.INACTIVE then
		self:AddObjectivePoint("Kill!", motherCrab.AboveHUDPos+Vector(0, -16), self.PlayerTeam, GameActivity.ARROWDOWN);
		if self.mamaJumpTimer:LeftTillSimMS(3000) < 0 and MovableMan:IsActor(crabTarget) and SceneMan:GetTerrMatter(motherCrab.Pos.X, motherCrab.Pos.Y + motherCrab:GetSpriteHeight() * 0.5) then
			local jumpVector = Vector((crabTarget.Pos.X - motherCrab.Pos.X) * 0.045, -15 + ((crabTarget.Pos.Y - motherCrab.Pos.Y) * 0.025));
			motherCrab.Vel = motherCrab.Vel + jumpVector:SetMagnitude(math.min(jumpVector.Magnitude, 30));
			motherCrab.Status = Actor.UNSTABLE;
			self.mamaJumpTimer:Reset();
		end
	elseif self.mamaAggressive == true and MovableMan:IsParticle(eggSac) then
		self:AddObjectivePoint("Destroy!", eggSac.Pos+Vector(0,-16), self.PlayerTeam, GameActivity.ARROWDOWN);
	end
	if eggSac and MovableMan:IsParticle(eggSac) then
		eggSac.Throttle = 2/(1 + (crabcount + eggSac.WoundCount) * 0.1) - 1;
		eggSac.SpriteAnimDuration = 600 - 300 * eggSac.Throttle;
	else
		eggSac = nil;
		self.eggSacID = eggSac and eggSac.UniqueID;
	end

	--Reading the console
	--A deleted MO's memory goes to the next MO of its class, so the lit screen is kept by UniqueID and found again here.
	local litscreen = self.litscreenID and MovableMan:FindObjectByUniqueID(self.litscreenID);
	litscreen = litscreen and _G["To" .. litscreen.ClassName](litscreen);
	if playerInsideConsoleArea == 1 or self.WinnerTeam == self.PlayerTeam then
		if not MovableMan:IsParticle(litscreen) then
			litscreen = CreateAEmitter("Lit Screen");
			litscreen:EnableEmission(true);
			litscreen.Pos = Vector(1104, 612);
			self.litscreenID = litscreen.UniqueID;
			MovableMan:AddParticle(litscreen);
		end
		if self.decipherTimer:LeftTillSimMS(3000) > 0 then
			self:AddObjectivePoint("Loading... " .. math.ceil(self.decipherTimer:LeftTillSimMS(3000)/1000) .. " seconds left.", Vector(1104, 600), self.PlayerTeam, GameActivity.ARROWDOWN);
		elseif self.decipherTimer:IsPastSimMS(3000) then
			local textTime = 5000;
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				if self:PlayerActive(player) and self:PlayerHuman(player) then
					local screen = self:ScreenOfPlayer(player);
					FrameMan:SetScreenText("These are cartesian coordinates...  Where could they possibly lead to?", screen, 0, textTime, true);
				end
			end
			self.WinnerTeam = self.PlayerTeam;
			self:ClearObjectivePoints();
			if self.decipherTimer:IsPastSimMS(3000 + textTime) then
				ActivityMan:EndActivity();
			end
		end
	else
		self.decipherTimer:Reset();
		if MovableMan:IsParticle(litscreen) then
			litscreen.Lifetime = 1;
		end
	end

	if self.passedPitfall == true and playerInsideConsoleArea == 0 then
		self:AddObjectivePoint("Investigate!", Vector(1104, 600), self.PlayerTeam, GameActivity.ARROWDOWN);
	end

	if invest2obj == 1 then
		self:AddObjectivePoint("Get a digging tool and dig!", Vector(1400, 400), self.PlayerTeam, GameActivity.ARROWDOWN);
	end
	 --Sort the objective points
	self:YSortObjectivePoints();
end