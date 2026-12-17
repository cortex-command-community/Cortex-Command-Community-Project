function Create(self)
	self.ageRatio = 1;
	--A separate delay for lifetime control is used to preserve animation speed
	self.deleteDelay = self.PresetName:find("Short") and self.Lifetime * RangeRand(0.1, 0.2) or self.Lifetime;
	--Define Throttle for non-emitter particles
	if self.Throttle == nil then
		self.Throttle = 0;
	end
	
	-- extra hurty particle toggle when on ground/without target
	self.extraParticles = self:NumberValueExists("ExtraParticles") or false;
	
	-- team awareness toggle... friendly fire hahahahahahaah
	self.teamAware = self:NumberValueExists("TeamAware") or false;
	
	self.flameLingerChance = self:NumberValueExists("FlameLingerChance") and self:GetNumberValue("FlameLingerChance") or 0.5;
	
	-- i am not sure why this grass interaction occurs, but i'm not going to remove it, Chesterton's Fence and all
	self.grassInteraction = self:NumberValueExists("DisableGrassInteraction") and false or true;

	self.extraPar = nil;
	self.damage = 0;
end

function ThreadedUpdate(self)
	self.ageRatio = 1 - self.Age/self.deleteDelay;
	self:NotResting();
	--TODO: Use Throttle to combine multiple flames into one
	self.Throttle = self.Throttle - TimerMan.DeltaTimeMS/self.Lifetime;
	self.damage = 0;

	--A deleted object's memory goes to the next object of its class, so the target is found again by its UniqueID instead of kept.
	local target = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);
	if target and IsMOSRotating(target) and target.ID ~= rte.NoMOID and (not target.ToDelete) and (self.teamAware == false or target.Team ~= self.Team) then
		target = ToMOSRotating(target);
		self.Vel = Vector();
		self.Pos = target.Pos + Vector(self.stickOffset.X, self.stickOffset.Y):RadRotate(target.RotAngle - self.targetStickAngle);
		local actor = target:GetRootParent();
		if IsActor(actor) then
			actor = ToActor(actor);
			self.damage = math.max(target.DamageMultiplier * (self.Throttle + 1), 0.1)/((actor.Mass - actor.InventoryMass) * 0.25 + target.Material.StructuralIntegrity);
			--Stop, drop and roll!
			self.deleteDelay = self.deleteDelay - math.abs(actor.AngularVel);
			self:RequestSyncedUpdate();
		end
	else
		self.targetID = nil;
		if self.extraParticles then
			local extraPar = CreateMOPixel("Plasma Flame Damage Particle");
			extraPar.Pos = self.Pos;
			extraPar.Team = self.Team;
			extraPar.IgnoresTeamHits = true;
			extraPar.Vel = self.Vel + Vector(RangeRand(-20, 20), -math.random(-10, 30));
			self.extraPar = extraPar;
			self:RequestSyncedUpdate();
		end
	end
	if self.Age > self.deleteDelay then
		self.ToDelete = true;
	end
end

function SyncedUpdate(self)
	local target = self.targetID and self.damage ~= 0 and MovableMan:FindObjectByUniqueID(self.targetID);
	local rootParent = target and target:GetRootParent();
	if rootParent and IsActor(rootParent) then
		local actor = ToActor(rootParent);
		actor.Health = actor.Health - self.damage;
	elseif self.extraPar then
		MovableMan:AddParticle(self.extraPar);
		self.extraPar = nil;
	end
end

function OnCollideWithMO(self, mo, rootMO)
	if self.targetID == nil then
		--Stick to objects on collision
		if not mo.ToDelete and IsMOSRotating(mo) and math.random() < self.ageRatio then
			self.targetID = mo.UniqueID;
			self.targetStickAngle = mo.RotAngle;
			local velOffset = self.PrevVel * rte.PxTravelledPerFrame * 0.5;
			local dist = SceneMan:ShortestDistance(mo.Pos, self.Pos + velOffset, SceneMan.SceneWrapsX);
			dist:SetMagnitude(math.max(dist.Magnitude - velOffset.Magnitude, 0));
			self.stickOffset = Vector(dist.X, dist.Y);
			
			self.deleteDelay = self.Lifetime;
		else
			self.deleteDelay = math.random(self.Age, self.Lifetime);
		end
		self.GlobalAccScalar = 0.9;
		self.HitsMOs = false;
	end
end

function OnCollideWithTerrain(self, terrainID)
	if self.grassInteraction and terrainID == rte.grassID then
		local newFlame = CreatePEmitter("Plasma Ground Flame", "MuIlaak.rte");
		newFlame.Pos = self.Pos;
		newFlame.Vel = self.Vel;
		MovableMan:AddParticle(newFlame);
		self.ToDelete = true;
	elseif self.HitsMOs then
		--Let the flames linger occasionally
		if math.random() < self.flameLingerChance then
			self.GlobalAccScalar = 0.9;
			self.deleteDelay = math.random(self.Age, self.Lifetime);
		end
		self.HitsMOs = false;
	end
end