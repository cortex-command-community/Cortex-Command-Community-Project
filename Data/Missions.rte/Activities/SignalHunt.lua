package.loaded.Constants = nil;
require("Constants");
require("Scripts/Shared/Activity_SpeedrunHelper")
require("Scripts/Shared/SecretCodeEntry");

function SignalHunt:StartActivity(isNewGame)
	self.humanLZ = SceneMan.Scene:GetArea("LZ Team 1");
	self.ambusherLZ = SceneMan.Scene:GetArea("LZ Team 2");

	self.caveArea = SceneMan.Scene:GetArea("Cave");
	self.innerCaveArea = SceneMan.Scene:GetArea("Inner Cave");
	self.innermostCaveArea = SceneMan.Scene:GetArea("Innermost Cave");

	self.outerZombieGeneratorArea = SceneMan.Scene:GetArea("Outer Zombie Generator");
	self.outerBombMakerArea = SceneMan.Scene:GetArea("Outer Bomb Maker");
	self.outerBombPickupArea = SceneMan.Scene:GetArea("Outer Bomb Pickup");

	self.innerZombieGeneratorArea = SceneMan.Scene:GetArea("Inner Zombie Generator");
	self.innerBombMakerArea = SceneMan.Scene:GetArea("Inner Bomb Maker");
	self.innerBombPickupArea = SceneMan.Scene:GetArea("Inner Bomb Pickup");

	self.controlCaseArea = SceneMan.Scene:GetArea("Control Case");

	self.fightStage = { beginFight = 0, inOuterCaveArea = 1, inInnerCaveArea = 2, inInnermostCaveArea = 3, ambushAndExtraction = 5 };

	self.humanTeam = Activity.TEAM_1;
	
	self.ambusherTeam = Activity.TEAM_2;
	self:SetTeamAISkill(self.ambusherTeam, self.Difficulty);
	
	self.zombieTeam = Activity.TEAM_3;
	self:SetTeamAISkill(self.zombieTeam, self.Difficulty);

	self:SetLZArea(self.humanTeam, self.humanLZ);

	self.screenTextTimer = Timer();
	self.screenTextTimeLimit = 7500;
	self.noControlChipTimer = Timer();

	self.humanTeamTechName = self:GetTeamTech(self.humanTeam);
	self.ambusherTeamTechName = "Ronin.rte";

	self:SetupDifficultySettings();
	
	self.secretIndex = SecretCodeEntry.Setup(SignalHunt.DoSecret, self, 2);

	self.brainDead = {};

	if isNewGame then
		self:StartNewGame();
	else
		self:ResumeLoadedGame();
	end
end

function SignalHunt:OnSave()
	self:SaveNumber("screenTextTimer.ElapsedSimTimeMS", self.screenTextTimer.ElapsedSimTimeMS);

	self:SaveNumber("currentFightStage", self.currentFightStage);
	self:SaveNumber("evacuationRocketSpawned", self.evacuationRocketSpawned and 1 or 0);
	self:SaveNumber("secretActivated", self.secretIndex == nil and 1 or 0);

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			self:SaveNumber("brainDead." .. tostring(player), self.brainDead[player] and 1 or 0);
		end
	end
end

function SignalHunt:StartNewGame()
	--A deleted MO's memory goes to the next MO of its class, so the inner bomb maker is kept by UniqueID and found again here.
	local innerBombMaker = self.innerBombMakerID and MovableMan:FindObjectByUniqueID(self.innerBombMakerID);
	innerBombMaker = innerBombMaker and _G["To" .. innerBombMaker.ClassName](innerBombMaker);
	--A deleted MO's memory goes to the next MO of its class, so the inner zombie generator is kept by UniqueID and found again here.
	local innerZombieGenerator = self.innerZombieGeneratorID and MovableMan:FindObjectByUniqueID(self.innerZombieGeneratorID);
	innerZombieGenerator = innerZombieGenerator and _G["To" .. innerZombieGenerator.ClassName](innerZombieGenerator);
	--A deleted MO's memory goes to the next MO of its class, so the outer bomb maker is kept by UniqueID and found again here.
	local outerBombMaker = self.outerBombMakerID and MovableMan:FindObjectByUniqueID(self.outerBombMakerID);
	outerBombMaker = outerBombMaker and _G["To" .. outerBombMaker.ClassName](outerBombMaker);
	--A deleted MO's memory goes to the next MO of its class, so the outer zombie generator is kept by UniqueID and found again here.
	local outerZombieGenerator = self.outerZombieGeneratorID and MovableMan:FindObjectByUniqueID(self.outerZombieGeneratorID);
	outerZombieGenerator = outerZombieGenerator and _G["To" .. outerZombieGenerator.ClassName](outerZombieGenerator);
	--A deleted MO's memory goes to the next MO of its class, so the control case is kept by UniqueID and found again here.
	local controlCase = self.controlCaseID and MovableMan:FindObjectByUniqueID(self.controlCaseID);
	controlCase = controlCase and _G["To" .. controlCase.ClassName](controlCase);

	MusicMan:PlayDynamicSong("Generic Battle Music");

	self.speedrunData = ActivitySpeedrunHelper.Setup(self, self.DoSpeedrunMode);

	self:SetTeamFunds(self:GetStartingGold(), self.humanTeam);

	self.currentFightStage = self.fightStage.beginFight;
	self.evacuationRocketSpawned = false;

	for actor in MovableMan.AddedActors do
		if actor.Team == self.zombieTeam then
			actor.AIMode = Actor.AIMODE_PATROL;
		end
	end

	if self:GetFogOfWarEnabled() then
		local fogResolution = 4;
		SceneMan:MakeAllUnseen(Vector(fogResolution, fogResolution), self.humanTeam);
		SceneMan:MakeAllUnseen(Vector(fogResolution, fogResolution), self.ambusherTeam);
		SceneMan:MakeAllUnseen(Vector(fogResolution, fogResolution), self.zombieTeam);

		-- Hide everything inside the cave from the human player.
		local topRightCornerOfCave;
		for box in self.caveArea.Boxes do
			topRightCornerOfCave = box.Corner + Vector(box.Width, 0); -- Note: This assumes that there's only one box in the area, so its top right corner is the top right corner of the area.
			break;
		end

		-- Reveal outside areas for the investigator and ambushers.
		for x = topRightCornerOfCave.X + 27, SceneMan.SceneWidth - 1, fogResolution do
			local altitude = Vector(0, 0);
			SceneMan:CastTerrainPenetrationRay(Vector(x, 0), Vector(0, SceneMan.Scene.Height), altitude, 50, 0);
			if altitude.Y > 1 then
				SceneMan:RevealUnseenBox(x - 10, 0, fogResolution + 20, altitude.Y + 10, self.humanTeam);
				SceneMan:RevealUnseenBox(x - 10, 0, fogResolution + 20, altitude.Y + 10, self.ambusherTeam);
			end
		end

		-- Zombies are dumb so they get NO advance knowledge.
	end

	outerZombieGenerator = CreateAEmitter("Zombie Generator");
	self.outerZombieGeneratorID = outerZombieGenerator and outerZombieGenerator.UniqueID;
	outerZombieGenerator.Pos = self.outerZombieGeneratorArea:GetCenterPoint();
	outerZombieGenerator.Team = self.zombieTeam;
	outerZombieGenerator:EnableEmission(false);
	for emission in outerZombieGenerator.Emissions do
		emission.ParticlesPerMinute = emission.ParticlesPerMinute * self.zombieSpawnDifficultyMultiplier;
	end
	outerZombieGenerator.SpriteAnimDuration = outerZombieGenerator.SpriteAnimDuration / self.zombieSpawnDifficultyMultiplier;
	MovableMan:AddParticle(outerZombieGenerator);

	outerBombMaker = CreateAEmitter("Bomb Maker");
	self.outerBombMakerID = outerBombMaker and outerBombMaker.UniqueID;
	outerBombMaker.Pos = self.outerBombMakerArea:GetCenterPoint();
	outerBombMaker.RotAngle = 5.9;
	outerBombMaker.Team = self.zombieTeam;
	outerBombMaker:EnableEmission(false);
	for emission in outerBombMaker.Emissions do
		emission.ParticlesPerMinute = emission.ParticlesPerMinute * self.zombieSpawnDifficultyMultiplier;
	end
	MovableMan:AddParticle(outerBombMaker);

	innerZombieGenerator = CreateAEmitter("Zombie Generator");
	self.innerZombieGeneratorID = innerZombieGenerator and innerZombieGenerator.UniqueID;
	innerZombieGenerator.Pos = self.innerZombieGeneratorArea:GetCenterPoint();
	innerZombieGenerator.Team = self.zombieTeam;
	innerZombieGenerator:EnableEmission(false);
	for emission in innerZombieGenerator.Emissions do
		emission.ParticlesPerMinute = emission.ParticlesPerMinute * self.zombieSpawnDifficultyMultiplier;
	end
	innerZombieGenerator.SpriteAnimDuration = innerZombieGenerator.SpriteAnimDuration / self.zombieSpawnDifficultyMultiplier;
	MovableMan:AddParticle(innerZombieGenerator);

	innerBombMaker = CreateAEmitter("Bomb Maker");
	self.innerBombMakerID = innerBombMaker and innerBombMaker.UniqueID;
	innerBombMaker.Pos = self.innerBombMakerArea:GetCenterPoint();
	innerBombMaker.RotAngle = 5.1;
	innerBombMaker.Team = self.zombieTeam;
	innerBombMaker:EnableEmission(false);
	for emission in innerBombMaker.Emissions do
		emission.ParticlesPerMinute = emission.ParticlesPerMinute * self.zombieSpawnDifficultyMultiplier;
	end
	MovableMan:AddParticle(innerBombMaker);

	controlCase = CreateMOSRotating("Control Chip Case");
	self.controlCaseID = controlCase and controlCase.UniqueID;
	controlCase.Pos = self.controlCaseArea:GetCenterPoint();
	controlCase.Team = self.zombieTeam;
	MovableMan:AddParticle(controlCase);

	self:SetupHumanPlayerBrains();
end

function SignalHunt:SetupDifficultySettings()
	self.zombieSpawnDifficultyMultiplier = 1;
	self.numberOfLooseBombsPerBombMaker = 1;
	self.numberOfAmbushingCraft = 3;
	if self.Difficulty <= Activity.CAKEDIFFICULTY then
		self.zombieSpawnDifficultyMultiplier = 0.25;
		self.numberOfAmbushingCraft = 0;
	elseif self.Difficulty <= Activity.EASYDIFFICULTY then
		self.zombieSpawnDifficultyMultiplier = 0.5;
		self.numberOfAmbushingCraft = 1;
	elseif self.Difficulty <= Activity.MEDIUMDIFFICULTY then
		self.zombieSpawnDifficultyMultiplier = 1;
		self.numberOfAmbushingCraft = 2;
	elseif self.Difficulty <= Activity.HARDDIFFICULTY then
		self.zombieSpawnDifficultyMultiplier = 2;
		self.numberOfLooseBombsPerBombMaker = 2;
		self.numberOfAmbushingCraft = 3;
	elseif self.Difficulty <= Activity.NUTSDIFFICULTY then
		self.zombieSpawnDifficultyMultiplier = 3;
		self.numberOfLooseBombsPerBombMaker = 3;
		self.numberOfAmbushingCraft = 4;
	else
		self.zombieSpawnDifficultyMultiplier = 4;
		self.numberOfLooseBombsPerBombMaker = 5;
		self.numberOfAmbushingCraft = 5;
	end
end

function SignalHunt:SetupHumanPlayerBrains()
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			self:SetTeamOfPlayer(player, self.humanTeam);
			if not self:GetPlayerBrain(player) then
				self.brainDead[player] = false;

				local humanTeamTechId = PresetMan:GetModuleID(self.humanTeamTechName);
				local actor;
				if humanTeamTechId ~= -1 and team == self.attackerTeam then
					actor = PresetMan:GetLoadout("Infantry Brain", humanTeamTechId, false);
					actor:RemoveInventoryItem("Constructor");
				else
					actor = RandomAHuman("Brains", humanTeamTechId);
					actor:AddInventoryItem(RandomHDFirearm("Weapons - Light", humanTeamTechId));
					actor:AddInventoryItem(RandomHDFirearm("Weapons - Secondary", humanTeamTechId));
				end
				actor.AIMode = Actor.AIMODE_SENTRY;

				local rocket = CreateACRocket("Rocket MK2");
				rocket.Pos = Vector(3100 - 50 * (player + 1), -100);
				rocket.Team = self:GetTeamOfPlayer(player);
				rocket:SetGoldValue(0);
				rocket:SetControllerMode(Controller.CIM_AI, -1);
				rocket.HUDVisible = false;
				rocket.PlayerControllable = false;
				rocket:AddInventoryItem(actor);
				MovableMan:AddActor(rocket);

				self:SetPlayerBrain(rocket, player);
				self:SetViewState(Activity.ACTORSELECT, player);
				self:SetActorSelectCursor(rocket.Pos, player);
				self:SetLandingZone(rocket.Pos, player);
				self:SetObservationTarget(rocket.Pos, player);
				self:SetDeathViewTarget(rocket.Pos, player);
			end
		end
	end
end

function SignalHunt:ResumeLoadedGame()
	local innerBombMaker = self.innerBombMakerID and MovableMan:FindObjectByUniqueID(self.innerBombMakerID);
	innerBombMaker = innerBombMaker and _G["To" .. innerBombMaker.ClassName](innerBombMaker);
	local innerZombieGenerator = self.innerZombieGeneratorID and MovableMan:FindObjectByUniqueID(self.innerZombieGeneratorID);
	innerZombieGenerator = innerZombieGenerator and _G["To" .. innerZombieGenerator.ClassName](innerZombieGenerator);
	local outerBombMaker = self.outerBombMakerID and MovableMan:FindObjectByUniqueID(self.outerBombMakerID);
	outerBombMaker = outerBombMaker and _G["To" .. outerBombMaker.ClassName](outerBombMaker);
	local outerZombieGenerator = self.outerZombieGeneratorID and MovableMan:FindObjectByUniqueID(self.outerZombieGeneratorID);
	outerZombieGenerator = outerZombieGenerator and _G["To" .. outerZombieGenerator.ClassName](outerZombieGenerator);
	--A deleted MO's memory goes to the next MO of its class, so the evacuation rocket is kept by UniqueID and found again here.
	local evacuationRocket = self.evacuationRocketID and MovableMan:FindObjectByUniqueID(self.evacuationRocketID);
	evacuationRocket = evacuationRocket and _G["To" .. evacuationRocket.ClassName](evacuationRocket);
	local controlCase = self.controlCaseID and MovableMan:FindObjectByUniqueID(self.controlCaseID);
	controlCase = controlCase and _G["To" .. controlCase.ClassName](controlCase);
	self.screenTextTimer.ElapsedSimTimeMS = self:LoadNumber("screenTextTimer.ElapsedSimTimeMS");

	self.currentFightStage = self:LoadNumber("currentFightStage");
	self.evacuationRocketSpawned = self:LoadNumber("evacuationRocketSpawned") ~= 0;
	if self:LoadNumber("secretActivated") ~= 0 then
		self.secretIndex = nil;
	end

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			self.brainDead[player] = self:LoadNumber("brainDead." .. tostring(player)) ~= 0;
			self:SetPlayerHadBrain(player, true);
			self:SetPlayerBrain(nil, player);
		end
	end

	for particle in MovableMan.AddedParticles do
		if particle.PresetName == "Zombie Generator" then
			if self.innerZombieGeneratorArea:IsInside(particle.Pos) then
				innerZombieGenerator = ToAEmitter(particle);
				self.innerZombieGeneratorID = innerZombieGenerator and innerZombieGenerator.UniqueID;
			elseif self.outerZombieGeneratorArea:IsInside(particle.Pos) then
				outerZombieGenerator = ToAEmitter(particle);
				self.outerZombieGeneratorID = outerZombieGenerator and outerZombieGenerator.UniqueID;
			end
		elseif particle.PresetName == "Bomb Maker" then
			if (particle.Pos - Vector(468, 276)):MagnitudeIsLessThan(5) then
				innerBombMaker = ToAEmitter(particle);
				self.innerBombMakerID = innerBombMaker and innerBombMaker.UniqueID;
			elseif (particle.Pos - Vector(1128, 276)):MagnitudeIsLessThan(5) then
				outerBombMaker = ToAEmitter(particle);
				self.outerBombMakerID = outerBombMaker and outerBombMaker.UniqueID;
			end
		elseif particle.PresetName == "Control Chip Case" then
			controlCase = ToMOSRotating(particle);
			self.controlCaseID = controlCase and controlCase.UniqueID;
		end
	end

	for actor in MovableMan.AddedActors do
		if self.evacuationRocketSpawned and not evacuationRocket and actor.Team == self.humanTeam and actor.ClassName == "ACRocket" then
			evacuationRocket = ToACRocket(actor);
			self.evacuationRocketID = evacuationRocket and evacuationRocket.UniqueID;
		end
	end
end

function SignalHunt:EndActivity()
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

function SignalHunt:DoGameOverCheck()
	if self.WinnerTeam == Activity.NOTEAM then
		local anyHumanHasBrain = false;
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if self:PlayerActive(player) and self:PlayerHuman(player) then
				local team = self:GetTeamOfPlayer(player);
				local brain = self:GetPlayerBrain(player);
				if brain ~= nil then
					anyHumanHasBrain = true;
				end
				if not brain or not MovableMan:ValidMO(brain) or not brain:HasObjectInGroup("Brains") then
					self:SetPlayerBrain(nil, player);

					local newBrain = MovableMan:GetUnassignedBrain(team);
					if self.brainDead[player] == false and newBrain and MovableMan:ValidMO(newBrain) then
						self:SetPlayerBrain(newBrain, player);
						self:SwitchToActor(newBrain, player, team);
						self:GetBanner(GUIBanner.RED, player):ClearText();
						anyHumanHasBrain = true;
					else
						self.brainDead[player] = true;
						self:ResetMessageTimer(player);
					end
				else
					-- Update the observation target to the brain, so that if/when it dies, the view flies to it in observation mode.
					self:SetObservationTarget(brain.Pos, player);
				end
			end
		end
		if not anyHumanHasBrain then
			self.WinnerTeam = self.ambusherTeam;
			ActivityMan:EndActivity();
			self.screenTextTimer:Reset();
		end
		if not self.secretIndex and MovableMan:GetTeamMOIDCount(self.humanTeam) == 0 and MovableMan:GetTeamMOIDCount(self.ambusherTeam) == 0 then
			self.WinnerTeam = self.zombieTeam;
			self.screenTextTimer:Reset();
		end
	elseif self.WinnerTeam == self.humanTeam then
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if self:PlayerActive(player) and self:PlayerHuman(player) then
				self:GetBanner(GUIBanner.RED, player):ClearText();
			end
		end
		if self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
			ActivityMan:EndActivity();
		end
	elseif self.WinnerTeam == self.zombieTeam then
		if self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
			ActivityMan:EndActivity();
		end
	end
end
	
function SignalHunt:DoSpeedrunMode()
	local innerBombMaker = self.innerBombMakerID and MovableMan:FindObjectByUniqueID(self.innerBombMakerID);
	innerBombMaker = innerBombMaker and _G["To" .. innerBombMaker.ClassName](innerBombMaker);
	local innerZombieGenerator = self.innerZombieGeneratorID and MovableMan:FindObjectByUniqueID(self.innerZombieGeneratorID);
	innerZombieGenerator = innerZombieGenerator and _G["To" .. innerZombieGenerator.ClassName](innerZombieGenerator);
	local outerBombMaker = self.outerBombMakerID and MovableMan:FindObjectByUniqueID(self.outerBombMakerID);
	outerBombMaker = outerBombMaker and _G["To" .. outerBombMaker.ClassName](outerBombMaker);
	local outerZombieGenerator = self.outerZombieGeneratorID and MovableMan:FindObjectByUniqueID(self.outerZombieGeneratorID);
	outerZombieGenerator = outerZombieGenerator and _G["To" .. outerZombieGenerator.ClassName](outerZombieGenerator);
	self.Difficulty = Activity.MAXDIFFICULTY;
	self:SetTeamFunds(0, self.humanTeam);
	
	MusicMan:PlayDynamicSong("Generic Boss Fight Music", "Default", true);
	
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			local rocket = self:GetPlayerBrain(player);
			rocket.PlayerControllable = true;
			rocket.HUDVisible = true;
			for item in rocket.Inventory do
				rocket:RemoveInventoryItem(item.ModuleName, item.PresetName);
			end
			local brain = CreateAHuman("Brain Robot", "Base.rte");
			brain:AddInventoryItem(CreateHDFirearm("Old Stock Pistol", "Base.rte"));
			brain.Team = self.humanTeam;
			rocket:AddInventoryItem(brain);
			self:SwitchToActor(rocket, player, self.humanTeam);
			-- Speedrun mode only works with a single human player, but if that ever changes, this break can be removed.
			break
		end
	end
	
	local currentZombieSpawnDifficultyMultiplier = self.zombieSpawnDifficultyMultiplier;
	self:SetupDifficultySettings();
	self:SetTeamAISkill(self.humanTeam, Activity.UNFAIRSKILL);
	self:SetTeamAISkill(self.zombieTeam, Activity.UNFAIRSKILL);
	self:SetTeamAISkill(self.ambusherTeam, Activity.UNFAIRSKILL);
	for emission in outerZombieGenerator.Emissions do
		emission.ParticlesPerMinute = emission.ParticlesPerMinute / currentZombieSpawnDifficultyMultiplier * self.zombieSpawnDifficultyMultiplier;
	end
	outerZombieGenerator.SpriteAnimDuration = outerZombieGenerator.SpriteAnimDuration * currentZombieSpawnDifficultyMultiplier / self.zombieSpawnDifficultyMultiplier;
	
	for emission in outerBombMaker.Emissions do
		emission.ParticlesPerMinute = emission.ParticlesPerMinute / currentZombieSpawnDifficultyMultiplier * self.zombieSpawnDifficultyMultiplier;
	end
	
	for emission in innerZombieGenerator.Emissions do
		emission.ParticlesPerMinute = emission.ParticlesPerMinute / currentZombieSpawnDifficultyMultiplier * self.zombieSpawnDifficultyMultiplier;
	end
	innerZombieGenerator.SpriteAnimDuration = innerZombieGenerator.SpriteAnimDuration * currentZombieSpawnDifficultyMultiplier / self.zombieSpawnDifficultyMultiplier;
	
	for emission in innerBombMaker.Emissions do
		emission.ParticlesPerMinute = emission.ParticlesPerMinute / currentZombieSpawnDifficultyMultiplier * self.zombieSpawnDifficultyMultiplier;
	end
end

function SignalHunt:DoAmbush()
	if self.ambusherLZ and self.numberOfAmbushingCraft > 0 then
		for craftNumber = 1, self.numberOfAmbushingCraft do
			local ambushingCraft = RandomACRocket("Craft", self.ambusherTeamTechName);
			if not ambushingCraft then
				ambushingCraft = RandomACRocket("Craft", "Base.rte");
			end
			ambushingCraft.Team = self.ambusherTeam;
			for box in self.ambusherLZ.Boxes do
				ambushingCraft.Pos = Vector(box.Corner.X + (75 * craftNumber), -100); -- Assumes only one box for LZ!
				break;
			end

			for passengerNumber = 1, 2 do
				local ambushingPassenger = RandomAHuman("Any", self.ambusherTeamTechName);
				ambushingPassenger.Team = self.ambusherTeam;
				if ambushingPassenger then
					ambushingPassenger:AddInventoryItem(RandomHDFirearm("Weapons - Primary", self.ambusherTeamTechName));
					ambushingPassenger:AddInventoryItem(RandomHDFirearm("Weapons - Secondary", self.ambusherTeamTechName));
					if PosRand() < 0.25 then
						ambushingPassenger:AddInventoryItem(RandomHDFirearm("Tools - Diggers", self.ambusherTeamTechName));
					end

					if craftNumber == 1 then
						ambushingPassenger.AIMode = Actor.AIMODE_GOTO;
						ambushingPassenger:ClearAIWaypoints();
						ambushingPassenger:AddAISceneWaypoint(self.innermostCaveArea:GetCenterPoint());
					else
						ambushingPassenger.AIMode = Actor.AIMODE_BRAINHUNT;
					end
				end
				ambushingCraft:AddInventoryItem(ambushingPassenger);
			end
			MovableMan:AddActor(ambushingCraft);
		end
	end
end

function SignalHunt:DoSecret(playersWhoCompletedCode)
	for _, player in pairs(playersWhoCompletedCode) do	
		local playerBrain = self:GetPlayerBrain(player)
		MovableMan:ChangeActorTeam(playerBrain, self.zombieTeam);
		self:SetTeamOfPlayer(player, self.zombieTeam);
		self:SetPlayerBrain(playerBrain, player);
		self:SwitchToActor(playerBrain, player, self.zombieTeam)
	end
	
	local otherHumanPlayersExist = self.HumanCount > #playersWhoCompletedCode;
	if otherHumanPlayersExist then
		self:SpawnEvacuationRocket();
	end
	
	local zombieWaypoint = SceneMan:MovePointToGround(self.humanLZ:GetCenterPoint(), 10, 10);
	for actor in MovableMan.Actors do
		if actor.Team == self.zombieTeam and not actor:IsPlayerControlled() then
			actor:ClearAIWaypoints();
			if otherHumanPlayersExist then
				actor.AIMode = Actor.AIMODE_BRAINHUNT;
			else
				actor.AIMode = Actor.AIMODE_GOTO;
				actor:AddAISceneWaypoint(zombieWaypoint);
			end
		end
	end
	self.secretIndex = nil;
	self.screenTextTimer:Reset();
end

function SignalHunt:DoZombieAndBombSpawns(zombieActorCount)
	local innerBombMaker = self.innerBombMakerID and MovableMan:FindObjectByUniqueID(self.innerBombMakerID);
	innerBombMaker = innerBombMaker and _G["To" .. innerBombMaker.ClassName](innerBombMaker);
	local innerZombieGenerator = self.innerZombieGeneratorID and MovableMan:FindObjectByUniqueID(self.innerZombieGeneratorID);
	innerZombieGenerator = innerZombieGenerator and _G["To" .. innerZombieGenerator.ClassName](innerZombieGenerator);
	local outerBombMaker = self.outerBombMakerID and MovableMan:FindObjectByUniqueID(self.outerBombMakerID);
	outerBombMaker = outerBombMaker and _G["To" .. outerBombMaker.ClassName](outerBombMaker);
	local outerZombieGenerator = self.outerZombieGeneratorID and MovableMan:FindObjectByUniqueID(self.outerZombieGeneratorID);
	outerZombieGenerator = outerZombieGenerator and _G["To" .. outerZombieGenerator.ClassName](outerZombieGenerator);
	for i = 1, 2 do
		local generatorToUse = i == 1 and outerZombieGenerator or innerZombieGenerator;
		local generatorEnabled = i == 1 and (self.currentFightStage >= self.fightStage.inOuterCaveArea) or (self.currentFightStage >= self.fightStage.inInnerCaveArea or outerZombieGenerator == nil or (self.Difficulty == Activity.MAXDIFFICULTY and self.currentFightStage >= self.fightStage.inOuterCaveArea));
		local bombMakerToUse = i == 1 and outerBombMaker or innerBombMaker;
		local bombPickupAreaToUse = i == 1 and self.outerBombPickupArea or self.innerBombPickupArea;

		if generatorToUse and MovableMan:ValidMO(generatorToUse) then
			local bombCount = 0;
			for item in MovableMan.Items do
				if bombPickupAreaToUse:IsInside(item.Pos) and item.PresetName == "Blue Bomb" then
					bombCount = bombCount + 1;
				end
			end
			if bombMakerToUse and MovableMan:ValidMO(bombMakerToUse) then
				bombMakerToUse:EnableEmission(generatorEnabled and bombCount < self.numberOfLooseBombsPerBombMaker);
			end
			generatorToUse:EnableEmission(generatorEnabled);
		else
			bombMakerToUse:EnableEmission(false);
		end
	end
end

function SignalHunt:UpdateScreenTextAndObjectiveArrows(humanActorCount)
	local evacuationRocket = self.evacuationRocketID and MovableMan:FindObjectByUniqueID(self.evacuationRocketID);
	evacuationRocket = evacuationRocket and _G["To" .. evacuationRocket.ClassName](evacuationRocket);
	--A deleted MO's memory goes to the next MO of its class, so the actor holding the control chip is kept by UniqueID and found again here.
	local actorHoldingControlChip = self.actorHoldingControlChipID and MovableMan:FindObjectByUniqueID(self.actorHoldingControlChipID);
	actorHoldingControlChip = actorHoldingControlChip and _G["To" .. actorHoldingControlChip.ClassName](actorHoldingControlChip);
	--A deleted MO's memory goes to the next MO of its class, so the control chip is kept by UniqueID and found again here.
	local controlChip = self.controlChipID and MovableMan:FindObjectByUniqueID(self.controlChipID);
	controlChip = controlChip and _G["To" .. controlChip.ClassName](controlChip);
	local controlCase = self.controlCaseID and MovableMan:FindObjectByUniqueID(self.controlCaseID);
	controlCase = controlCase and _G["To" .. controlCase.ClassName](controlCase);
	if self.speedrunData and ActivitySpeedrunHelper.SpeedrunActive(self.speedrunData) then
		FrameMan:ClearScreenText(0);
		FrameMan:SetScreenText(ActivitySpeedrunHelper.GetSpeedrunDuration(self.speedrunData), 0, 0, 1, ActivitySpeedrunHelper.SpeedrunCompleted(self.speedrunData));
		return;
	end
	if self.WinnerTeam == -1 then
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if self:PlayerActive(player) and self:PlayerHuman(player) then
				local brain = self:GetPlayerBrain(player);
				if brain and self.currentFightStage > self.fightStage.beginFight and (not actorHoldingControlChip or actorHoldingControlChip.UniqueID ~= brain.UniqueID) and (not evacuationRocket or evacuationRocket.UniqueID ~= brain.UniqueID) then
					self:AddObjectivePoint("Protect!", brain.AboveHUDPos, self.humanTeam, GameActivity.ARROWDOWN);
				elseif not brain then
					local screen = self:ScreenOfPlayer(player);
					FrameMan:ClearScreenText(screen);
					FrameMan:SetScreenText("Your brain has been lost!", screen, 333, -1, false);
				end
			end
		end

		if self.currentFightStage < self.fightStage.inOuterCaveArea then
			if not self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					if self:PlayerActive(player) and self:PlayerHuman(player) then
						local screen = self:ScreenOfPlayer(player);
						FrameMan:ClearScreenText(screen);
						FrameMan:SetScreenText("Contractor, we at Alchiral appreciate your cooperation and confidentiality on this assignment.\nPlease enter the cave to ascertain the source of the signal.", screen, 0, 1, false);
					end
				end
			else
				self:AddObjectivePoint("Enter the cave to find the source of the signal!", self.outerBombPickupArea:GetCenterPoint(), self.humanTeam, GameActivity.ARROWDOWN);
			end
			if humanActorCount < 1 and not self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit * 2) and self:GetTeamFunds(self.humanTeam) > 0 then
				self:AddObjectivePoint("More bodies are recommended to complete this contract!", self.humanLZ:GetCenterPoint(), self.humanTeam, GameActivity.ARROWDOWN);
			end
		elseif self.currentFightStage < self.fightStage.inInnerCaveArea then
			self:AddObjectivePoint("Proceed farther into the cave!", self.innerBombPickupArea:GetCenterPoint(), self.humanTeam, GameActivity.ARROWDOWN);
		elseif self.currentFightStage < self.fightStage.inInnermostCaveArea then
			if not self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					if self:PlayerActive(player) and self:PlayerHuman(player) then
						local screen = self:ScreenOfPlayer(player);
						FrameMan:ClearScreenText(screen);
						FrameMan:SetScreenText("Contractor, these cloning tubes are not your primary target.\nYou may destroy them if they are obstructing your progress, but your task is to find the source of the signal.\nProceed farther into the cave.", screen, 0, 1, false);
					end
				end
			else
				self:AddObjectivePoint("The signal is getting stronger, proceed farther into the cave!", controlCase.Pos + Vector(0, -100), self.humanTeam, GameActivity.ARROWDOWN);
			end
		elseif self.currentFightStage < self.fightStage.ambushAndExtraction and controlCase then
			if not self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					if self:PlayerActive(player) and self:PlayerHuman(player) then
						local screen = self:ScreenOfPlayer(player);
						FrameMan:ClearScreenText(screen);
						FrameMan:SetScreenText("Contractor, the signal is coming from that case; there is a modified Alchiral Cloning Control Chip inside it.\nDestroy the case and retrieve our property, once the chip is outside we will send a rocket to evacuate it to orbit.", screen, 0, 1, false);
					end
				end
			end
			self:AddObjectivePoint("Destroy the case and retrieve the control chip inside!", controlCase.Pos, self.humanTeam, GameActivity.ARROWDOWN);
		elseif self.currentFightStage == self.fightStage.ambushAndExtraction then
			if self.secretIndex == nil and not self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					if self:PlayerActive(player) and self:PlayerHuman(player) then
						local screen = self:ScreenOfPlayer(player);
						FrameMan:ClearScreenText(screen);
						FrameMan:SetScreenText(self:GetTeamOfPlayer(player) == self.humanTeam and "Get To The Rocket!!!" or "Y O U R   W I S H   I S   O U R   C O M M A N D,   O   D R E A D   L O R D\nW E   S H A L L   S L A U G H T E R   E V E R Y O N E", screen, 0, 1, true);
					end
				end
			else
				if not self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
					if not self.evacuationRocketSpawned and self.numberOfAmbushingCraft > 0 then
						for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
							if self:PlayerActive(player) and self:PlayerHuman(player) then
								local screen = self:ScreenOfPlayer(player);
								FrameMan:ClearScreenText(screen);
								FrameMan:SetScreenText("ALERT: Contractor, unknown hostiles are entering the area. They must not retrieve the Cloning Control Chip!", screen, 500, 1, true);
							end
						end
					end
				end
			end
			if controlChip and not actorHoldingControlChip then
				self:AddObjectivePoint("Pick up the Cloning Control Chip!", controlChip.Pos, self.humanTeam, GameActivity.ARROWDOWN);
			elseif actorHoldingControlChip then
				if actorHoldingControlChip.Team == self.humanTeam and (not evacuationRocket or actorHoldingControlChip.UniqueID ~= evacuationRocket.UniqueID) then
					self:AddObjectivePoint("Evacuate the Cloning Control Chip!", actorHoldingControlChip.AboveHUDPos, self.humanTeam, GameActivity.ARROWDOWN);
				elseif actorHoldingControlChip.Team ~= self.humanTeam then
					self:AddObjectivePoint("Kill to retrieve the Cloning Control Chip!", actorHoldingControlChip.AboveHUDPos, self.humanTeam, GameActivity.ARROWDOWN);
				end
			end
			if evacuationRocket and (not actorHoldingControlChip or actorHoldingControlChip.UniqueID ~= evacuationRocket.UniqueID) then
				self:AddObjectivePoint(self.secretIndex == nil and "Get To The Rocket!!!" or "Get the Cloning Control Chip to the rocket!", evacuationRocket.AboveHUDPos, self.humanTeam, GameActivity.ARROWDOWN);
			end
		end
	elseif self.WinnerTeam == self.humanTeam and not self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if self:PlayerActive(player) and self:PlayerHuman(player) then
				local screen = self:ScreenOfPlayer(player);
				FrameMan:ClearScreenText(screen);
				local endText = "Contractor, thank you for your efficient work. Your agreed-upon fee has been deposited to your account.\nWe at Alchiral are pleased with your performance, and look forward to a productive relationship with you in future.";
				if self.secretIndex == nil then
					endText = self:GetTeamOfPlayer(player) == self.humanTeam and "You may not have the chip, but at least you made it out after that betrayal!" or "D R E A D   L O R D,   T H E Y   H A V E   E S C A P E D   A N D   W I L L\nB R I N G   R U I N   D O W N   U P O N   U S   B E F O R E   W E   A R E   P R E P A R E D";
				end
				FrameMan:SetScreenText(endText, screen, 0, 1, true);
			end
		end
	elseif self.WinnerTeam == self.zombieTeam and not self.screenTextTimer:IsPastSimMS(self.screenTextTimeLimit) then
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if self:PlayerActive(player) and self:PlayerHuman(player) and self:GetTeamOfPlayer(player) == self.zombieTeam then
				local screen = self:ScreenOfPlayer(player);
				FrameMan:ClearScreenText(screen);
				FrameMan:SetScreenText("A    G R A N D    V I C T O R Y ,   Y O U R    H O R D E    S H A L L    G R O W    A N D    C O N Q U E R    T H I S    P L A N E T", screen, 0, 1, true);
			end
		end
	end

	self:YSortObjectivePoints();
end

function SignalHunt:UpdateActivity()
	local evacuationRocket = self.evacuationRocketID and MovableMan:FindObjectByUniqueID(self.evacuationRocketID);
	evacuationRocket = evacuationRocket and _G["To" .. evacuationRocket.ClassName](evacuationRocket);
	local actorHoldingControlChip = self.actorHoldingControlChipID and MovableMan:FindObjectByUniqueID(self.actorHoldingControlChipID);
	actorHoldingControlChip = actorHoldingControlChip and _G["To" .. actorHoldingControlChip.ClassName](actorHoldingControlChip);
	local controlChip = self.controlChipID and MovableMan:FindObjectByUniqueID(self.controlChipID);
	controlChip = controlChip and _G["To" .. controlChip.ClassName](controlChip);
	local controlCase = self.controlCaseID and MovableMan:FindObjectByUniqueID(self.controlCaseID);
	controlCase = controlCase and _G["To" .. controlCase.ClassName](controlCase);
	self:ClearObjectivePoints();

	if (self.ActivityState == Activity.OVER) then
		return;
	end

	self:DoGameOverCheck();
	
	if self.speedrunData and not ActivitySpeedrunHelper.SpeedrunActive(self.speedrunData) then
		brainbot_spawned = false
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if self:PlayerActive(player) and self:PlayerHuman(player) and IsAHuman(self:GetPlayerBrain(player)) then
				brainbot_spawned = true
				break
			end
		end
		if brainbot_spawned then
			self.speedrunData = nil;
		else
			ActivitySpeedrunHelper.CheckForSpeedrun(self.speedrunData);
		end
	end

	if self.currentFightStage < self.fightStage.inOuterCaveArea then
		for actor in MovableMan.Actors do
			if actor.Team == self.humanTeam and self.caveArea:IsInside(actor.Pos) then
				self.currentFightStage = self.fightStage.inOuterCaveArea;
				self.screenTextTimer:Reset();
				break;
			end
		end
	elseif self.currentFightStage < self.fightStage.inInnerCaveArea then
		for actor in MovableMan.Actors do
			if actor.Team == self.humanTeam and self.innerCaveArea:IsInside(actor.Pos) then
				self.currentFightStage = self.fightStage.inInnerCaveArea;
				self.screenTextTimer:Reset();
				break;
			end
		end
	elseif self.currentFightStage < self.fightStage.inInnermostCaveArea then
		for actor in MovableMan.Actors do
			if actor.Team == self.humanTeam and self.innermostCaveArea:IsInside(actor.Pos) then
				self.currentFightStage = self.fightStage.inInnermostCaveArea;
				self.screenTextTimer:Reset();
				break;
			end
		end
	elseif self.currentFightStage < self.fightStage.ambushAndExtraction and controlChip then
		self.currentFightStage = self.fightStage.ambushAndExtraction;
		self.screenTextTimer:Reset();
		self:DoAmbush();
	elseif self.currentFightStage == self.fightStage.ambushAndExtraction then
		for actor in MovableMan.Actors do
			if actor.Team == self.ambusherTeam and self.innermostCaveArea:IsInside(actor.Pos) then
				actor.AIMode = Actor.AIMODE_BRAINHUNT;
			end
		end

		if actorHoldingControlChip and actorHoldingControlChip.Team == self.humanTeam then
			if not self.speedrunData and self.secretIndex and SecretCodeEntry.IsValid(self.secretIndex) then
				SecretCodeEntry.Update(self.secretIndex);
			end
			if not self.evacuationRocketSpawned and not self.caveArea:IsInside(actorHoldingControlChip.Pos) then
				self:SpawnEvacuationRocket();
			end
		end
	end

	if controlCase and not MovableMan:ValidMO(controlCase) then
		controlCase = nil;
		self.controlCaseID = controlCase and controlCase.UniqueID;
		self.noControlChipTimer:Reset();
	elseif not controlCase and not controlChip then
		for item in MovableMan.Items do
			if item.PresetName == "Control Chip" then
				controlChip = item;
				self.controlChipID = controlChip and controlChip.UniqueID;
				break;
			end
		end
	elseif controlChip and not MovableMan:ValidMO(controlChip) then
		controlChip = nil;
		self.controlChipID = controlChip and controlChip.UniqueID;
	end

	local humanActorCount = 0;
	local zombieActorCount = 0;
	for actor in MovableMan.Actors do
		if actor.Team == self.humanTeam and not actor:IsInGroup("Brains") then
			humanActorCount = humanActorCount + 1;
		end
		if actor.Team == self.zombieTeam then
			zombieActorCount = zombieActorCount + 1;
		end
		if actor:HasObject("Control Chip") then
			actorHoldingControlChip = actor;
			self.actorHoldingControlChipID = actorHoldingControlChip and actorHoldingControlChip.UniqueID;
		end
	end
	if actorHoldingControlChip and (not MovableMan:ValidMO(actorHoldingControlChip) or not actorHoldingControlChip:HasObject("Control Chip")) then
		actorHoldingControlChip = nil;
		self.actorHoldingControlChipID = actorHoldingControlChip and actorHoldingControlChip.UniqueID;
	end

	if evacuationRocket and not MovableMan:ValidMO(evacuationRocket) then
		evacuationRocket = nil;
		self.evacuationRocketID = evacuationRocket and evacuationRocket.UniqueID;
		self.evacuationRocketSpawned = false;
	elseif evacuationRocket then
		local rocketShouldEvacuate = evacuationRocket:HasObject("Control Chip") or (self.secretIndex == nil and evacuationRocket:HasObjectInGroup("Brains"));
		if not rocketShouldEvacuate and evacuationRocket.Vel:MagnitudeIsLessThan(1) then
			evacuationRocket:OpenHatch();
		elseif rocketShouldEvacuate then
			evacuationRocket.AIMode = Actor.AIMODE_RETURN;
		end
	end

	if not controlCase and not controlChip and not actorHoldingControlChip then
		if self.noControlChipTimer:IsPastSimMS(100) then
			controlChip = CreateHeldDevice("Control Chip", "Missions.rte");
			self.controlChipID = controlChip and controlChip.UniqueID;
			controlChip.Pos = self.controlCaseArea:GetCenterPoint();
			MovableMan:AddItem(controlChip);
		end
	else
		self.noControlChipTimer:Reset();
	end

	self:DoZombieAndBombSpawns(zombieActorCount);

	self:UpdateScreenTextAndObjectiveArrows(humanActorCount);
end

function SignalHunt:CraftEnteredOrbit(orbitedCraft)
	if orbitedCraft:HasObject("Control Chip") or (self.secretIndex == nil and orbitedCraft.Team == self.humanTeam and orbitedCraft:HasObjectInGroup("Brains")) then
		self.WinnerTeam = self.humanTeam;
		if self.speedrunData then
			ActivitySpeedrunHelper.CompleteSpeedrun(self.speedrunData);
		end
		self.screenTextTimer:Reset();
	end
end

function SignalHunt:SpawnEvacuationRocket()
	local evacuationRocket = self.evacuationRocketID and MovableMan:FindObjectByUniqueID(self.evacuationRocketID);
	evacuationRocket = evacuationRocket and _G["To" .. evacuationRocket.ClassName](evacuationRocket);
	evacuationRocket = CreateACRocket("Rocket MK2", "Base.rte");
	self.evacuationRocketID = evacuationRocket and evacuationRocket.UniqueID;
	evacuationRocket.Pos = Vector(self.humanLZ:GetCenterPoint().X, -100);
	if self.speedrunData then
		evacuationRocket.Pos.Y = 0; -- Start the rocket lower for speedruns, so it's more likely to be on the ground if the rush to it.
	end
	evacuationRocket.Team = self.humanTeam;
	evacuationRocket:SetControllerMode(Controller.CIM_AI, -1);
	evacuationRocket.HUDVisible = false;
	evacuationRocket.PlayerControllable = false;
	evacuationRocket.AIMode = Actor.AIMODE_STAY;
	evacuationRocket:SetGoldValue(0);
	MovableMan:AddActor(evacuationRocket);
	self.evacuationRocketSpawned = true;
end