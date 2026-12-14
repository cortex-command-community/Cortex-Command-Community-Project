dofile("Base.rte/Constants.lua")
require("AI/NativeCrabAI")

function Create(self)
	self.AI = NativeCrabAI:Create(self)
	self.SearchTimer = Timer()
	self.radarRange = 1024
	self.ValidTargets = {}
	self.Frame = 1

	-- The "AA-Drone Ammo Counter" object tracks ammo across battles and reduce gold cost of the carrier
	if self:HasObject("AA-Drone Ammo Counter") then
		if self.InventorySize == 1 then
			self.Frame = 2 -- One SAM left
		else
			self.Frame = 0 -- Out of ammo
		end
	end

	function self.UpdateInertSAM(self, sam, samTarget)
		if self.SearchTimer:IsPastSimMS(300) then
			local ArmedSAM = CreateAEmitter("Armed SAM", "Base.rte")
			if ArmedSAM then
				sam.ToDelete = true
				sam.HitsMOs = false
				sam.GetsHitByMOs = false

				ArmedSAM.Pos = sam.Pos
				ArmedSAM.Vel = sam.Vel
				ArmedSAM.Team = sam.Team
				ArmedSAM.IgnoresTeamHits = true
				ArmedSAM.RotAngle = sam.RotAngle
				ArmedSAM.AngularVel = sam.AngularVel

				self.proximityFuze = nil -- Reset the proximity fuze

				-- Don't target the center of a craft
				if samTarget.ClassName == "ACDropShip" then
					if samTarget.Pos.X > sam.Pos.X then
						self.SAM_Offset = Vector(-samTarget.Radius, 0) -- Left
					else
						self.SAM_Offset = Vector(samTarget.Radius, 0) -- Right
					end
				else
					self.SAM_Offset = Vector(0, samTarget.Radius * 0.5) -- Below
				end

				-- Initialize missile velocity history and targeting data
				self.SAM_AimPos = samTarget.Pos + samTarget:RotateOffset(self.SAM_Offset)
				self.SAM_LastVel = Vector(sam.Vel.X, sam.Vel.Y)

				MovableMan:AddMO(ArmedSAM)
				self.SAMID = ArmedSAM.UniqueID

				self.UpdateSAM = self.UpdateArmedSAM -- Use the UpdateArmedSAM-function from now on
			else
				self.SAMID = nil
			end
		else
			local angError = math.asin(Vector(0, -1):Cross(sam:RotateOffset(Vector(1, 0)))) -- The angle between missile facing and straight up
			sam.RotAngle = sam.RotAngle + math.min(math.max(angError, -0.02), 0.02)
			sam.AngularVel = sam.AngularVel * 0.95
		end
	end

	function self.UpdateArmedSAM(self, sam, samTarget)
		-- Find the velocity vector that will take the missile to the target
		local FutureVel = sam.Vel + (sam.Vel - self.SAM_LastVel) * 10
		local OptimalVel = SceneMan:ShortestDistance(sam.Pos, self.SAM_AimPos, false)
		local angError = math.asin(OptimalVel.Normalized:Cross(FutureVel.Normalized)) -- The angle between FutureVel and OptimalVel

		-- Gradually turn towards the optimal velocity vector
		sam.RotAngle = sam.RotAngle + math.min(math.max(angError, -0.04), 0.04)

		-- Gradually return the thruster to the starting position if the missile is facing the target
		if math.abs(angError) < 0.15 then
			sam.EmitAngle = sam.EmitAngle * 0.8 + math.pi * 0.2
		else
			sam.EmitAngle = math.max(math.min(sam.EmitAngle + angError * 0.1, 4.14), 2.14) -- Vector thrust
		end

		-- Detonate the missile when appropriate
		local range = SceneMan:ShortestDistance(
			sam.Pos,
			samTarget.Pos + samTarget:RotateOffset(self.SAM_Offset),
			false
		).Magnitude
		if self.proximityFuze then
			if range < 30 then
				sam:GibThis() -- The target is close enough; detonate
			elseif math.abs(angError) > 1.5 and range > self.proximityFuze then -- The missile is moving away from the target: detonate
				sam:GibThis()
			else
				self.proximityFuze = range
			end
		elseif range < 120 then -- The target is close: arm the proximity fuze
			self.proximityFuze = range
		end

		sam.AngularVel = sam.AngularVel * 0.96 + (sam.EmitAngle - math.pi) * 0.05 -- The vector thrust will cause the SAM to rotate
		self.SAM_LastVel = self.SAM_LastVel * 0.6 + sam.Vel * 0.4 -- Used to calculate the acceleration of the missile
		self.SAM_AimPos = self.SAM_AimPos * 0.6
			+ (
					samTarget.Pos
					+ samTarget:RotateOffset(self.SAM_Offset)
					+ samTarget.Vel * math.min(range / 50, 20)
				)
				* 0.4; -- Filter the AimPos to reduce noise
	end
end

function Update(self)
	-- A deleted object's memory goes to the next object of its class, so the missile and its target are found again by their UniqueIDs instead of kept
	local sam = self.SAMID and MovableMan:FindObjectByUniqueID(self.SAMID)
	sam = sam and IsAEmitter(sam) and ToAEmitter(sam) or nil
	local samTarget = self.SAM_TargetID and MovableMan:FindObjectByUniqueID(self.SAM_TargetID)
	samTarget = samTarget and IsActor(samTarget) and ToActor(samTarget) or nil

	if self.SAMID then -- Check if any old missile is alive
		if sam then
			if samTarget then
				self.UpdateSAM(self, sam, samTarget)
			else
				-- The target is not valid any more: replace the missile with an intert one
				if sam.PresetName == "Armed SAM" then
					local InertSAM = CreateAEmitter("Inert SAM", "Base.rte")
					if InertSAM then
						sam.ToDelete = true
						sam.HitsMOs = false
						sam.GetsHitByMOs = false

						InertSAM.Pos = sam.Pos
						InertSAM.Vel = sam.Vel
						InertSAM.RotAngle = sam.RotAngle
						InertSAM.AngularVel = sam.AngularVel
						InertSAM.Team = self.Team
						InertSAM.IgnoresTeamHits = true
						MovableMan:AddMO(InertSAM)
					end
				end

				self.SAMID = nil
				self.SAM_TargetID = nil
			end
		else
			self.SAMID = nil
		end
	elseif self.Frame > 0 and self.Vel.Largest < 12 then -- we have SAMs left
		-- Look from above the drone. Not from AboveHUDPos, since that goes by how the HUD was last drawn, which can't be allowed to change the simulation
		local ScanPos = self.Pos + Vector(0, -self.Height * 0.5 - 6)
		if #self.ValidTargets < 1 then -- Find valid targets
			if self.SearchTimer:IsPastSimMS(100) then
				self.SearchTimer:Reset() -- Only search a few times/sec to reduce calculations per update

				-- Only look for targets if there are no obstacles above us
				local Trace = self:RotateOffset(Vector(0, -200))
				if not SceneMan:CastStrengthRay(self.Pos, Trace, 5, Vector(), 9, -1, true) then -- Terrain str 5
					local obstructed = false
					local ID = SceneMan:CastMORay(ScanPos, Trace, self.ID, self.IgnoresWhichTeam, 0, true, 15)
					if ID < rte.NoMOID then
						local MO = MovableMan:GetMOFromID(ID)
						if ID ~= MO.RootID then
							MO = MovableMan:GetMOFromID(MO.RootID)
						end

						if MO.Team == self.Team then
							obstructed = true -- The MO above us is on our team: don't shoot
						end
					end

					if not obstructed then
						local Dist, range, angle
						for Act in MovableMan.Actors do
							if Act.Team ~= self.Team and not Act:IsDead() and Act:HasObjectInGroup("Craft") then
								Dist = SceneMan:ShortestDistance(self.Pos, Act.Pos + Act.Vel * 9, false)
								if
									Act.Vel.Y > 0 or ((Dist.X > 0 and Act.Vel.X < -5) or (Dist.X < 0 and Act.Vel.X > 5))
								then -- Only shoot at craft moving down, or moving towards us
									range = Dist.Magnitude - Act.Radius
									if range < self.radarRange then -- Shoot at enemy craft within radarRange pixels
										angle = math.abs(
											math.asin(Dist.Normalized:Cross(self:RotateOffset(Vector(0, -1))))
										)
										if angle < 1.7 then -- Search in a ~200 degree arc above us
											table.insert(
												self.ValidTargets,
												{
													actorID = Act.UniqueID,
													priority = angle / 3
														+ range / 300
														+ (3 - Act.Health / 100)
														- math.abs(Act.AngularVel),
												}
											) -- prioritize close, damaged targets that are straight above us that does not spin
										end
									end
								end
							end
						end
					end
				end
			end

			-- Sort the targets in ascending order
			if #self.ValidTargets > 1 then
				table.sort(self.ValidTargets, function(A, B)
					return A.priority > B.priority
				end)
			end

			-- Store brain location
			local GmActiv = ActivityMan:GetActivity()
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				if GmActiv:PlayerActive(player) and GmActiv:GetTeamOfPlayer(player) == self.Team then
					local Brain = GmActiv:GetPlayerBrain(player)
					if Brain and MovableMan:IsActor(Brain) then
						self.MyBrainPos = Vector(Brain.Pos.X, Brain.Pos.Y)
					end

					break
				end
			end
		else -- Check if the missile have a clear line of sight to any of the selected targets
			local NewTarget = MovableMan:FindObjectByUniqueID(table.remove(self.ValidTargets).actorID) -- Only check one target to reduce calculations per update
			NewTarget = NewTarget and IsActor(NewTarget) and ToActor(NewTarget) or nil
			if NewTarget and not NewTarget:IsDead() then
				local Trace = SceneMan:ShortestDistance(ScanPos, NewTarget.Pos, false)
				-- Don't shoot at targets that are out of reach
				if Trace.Magnitude < self.radarRange then
					-- Don't shoot at targets that are very close to the brain
					if
						SceneMan:ShortestDistance(self.MyBrainPos or self.Pos, NewTarget.Pos, false).Largest
							- NewTarget.Radius
						> 120
					then
						-- First do a very inexact scan of half the distance to the target for friendly dropships and terrain
						if
							SceneMan:CastObstacleRay(
								ScanPos,
								Trace * 0.5,
								Vector(),
								Vector(),
								self.ID,
								self.IgnoresWhichTeam,
								0,
								25
							) < 0
						then
							-- If nothing was found, do a more exact scan for terrain all the way to the target
							if not SceneMan:CastStrengthRay(ScanPos, Trace, 5, Vector(), 9, -1, true) then -- Terrain str 5
								self.SearchTimer:Reset()

								-- Spawn the SAM
								local sam = CreateAEmitter("Inert SAM", "Base.rte")
								if sam then
									local SpawnOffset = Vector(0, -15)
									if self.Frame < 2 then
										self.Frame = 2 -- Remove the left SAM
										SpawnOffset.X = -10
									else
										self.Frame = 0 -- Remove the right SAM
										SpawnOffset.X = 10
									end

									sam.Team = self.Team
									sam.RotAngle = self.RotAngle + 1.571
									sam.AngularVel = self.AngularVel
									sam.Pos = self.Pos + self:RotateOffset(SpawnOffset)
									sam.Vel = self.Vel + self:RotateOffset(Vector(0, -17))
									sam.IgnoresTeamHits = true
									sam:TriggerBurst()
									MovableMan:AddMO(sam)
									self.SAMID = sam.UniqueID

									self.armedSAM = false
									self.SAM_TargetID = NewTarget.UniqueID

									-- Call this function to update the missile
									self.UpdateSAM = self.UpdateInertSAM
								end

								-- Add an invisible object to the inventory to track ammo
								local AmmoCounter = CreateMOSRotating("AA-Drone Ammo Counter", "Base.rte")
								if AmmoCounter then
									self:AddInventoryItem(AmmoCounter)
								end
							end
						end
					end
				end
			end
		end
	end
end

function UpdateAI(self)
	self.AI:Update(self)
end

function Destroy(self)
	self.AI:Destroy(self)
end
