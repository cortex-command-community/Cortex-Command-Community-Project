function Create(self)
	--Collide with objects and deploy the destroy effect.
	self.CheckCollision = function(inverted)
		local trace = self.Vel * rte.PxTravelledPerFrame;
		if inverted then
			trace = trace * (-1);
		end
		local moid = SceneMan:CastMORay(self.Pos, trace, rte.NoMOID, -2, rte.airID, true, 1);
		if moid ~= rte.NoMOID then
			local hitPos = Vector();
			SceneMan:CastFindMORay(self.Pos, trace, moid, hitPos, rte.airID, true, 1);
			local target = ToMOSRotating(MovableMan:GetMOFromID(moid));
			if target and (target.Team ~= self.Team or (target.WoundCount > 0 and target.PresetName ~= "Nano Rifle")) then
				self.deleteNextFrame = true;
				self.Vel = (SceneMan:ShortestDistance(self.Pos, hitPos, true)/TimerMan.DeltaTimeSecs)/GetPPM();

				local effect = CreateAEmitter("Nanobot Effect", "Techion.rte");
				effect.Sharpness = target.UniqueID;
				effect.Pos = hitPos + SceneMan:ShortestDistance(hitPos, target.Pos, true):SetMagnitude(3);
				effect.Vel = target.Vel;
				effect.Team = self.Team;
				MovableMan:AddParticle(effect);
			end
		end
	end
	--Speed at which this can actually activate.
	self.speedThreshold = 100;

	self.deleteNextFrame = false;
	--Check backward.
	self.CheckCollision(true);

	self.trailLength = 50;

	local trailPar = CreateMOPixel("Nano Rifle Trail Glow");
	trailPar.Pos = self.Pos;
	trailPar.Vel = self.Vel * 0.1;
	trailPar.Lifetime = 60;
	MovableMan:AddParticle(trailPar);
	self.trailParID = trailPar.UniqueID;

	self.lastVel = Vector(self.Vel.X, self.Vel.Y);
end

function Update(self)
	--A deleted object's memory goes to the next object of its class, which MovableMan:IsParticle accepts, so the trail is found again by its UniqueID.
	local trailPar = not self.ToDelete and MovableMan:FindObjectByUniqueID(self.trailParID);
	if trailPar then
		trailPar.Pos = self.Pos - Vector(self.lastVel.X, self.lastVel.Y):SetMagnitude(math.min(self.lastVel.Magnitude * rte.PxTravelledPerFrame, self.trailLength) * 0.5);
		trailPar.Vel = self.lastVel * 0.5;
		trailPar.Lifetime = self.Age + TimerMan.DeltaTimeMS;
	end

	if self.deleteNextFrame then
		self.ToDelete = true;
	elseif self.Vel:MagnitudeIsGreaterThan(self.speedThreshold) then
		--Check forward.
		self.CheckCollision(false);
	end
	
	self.lastVel = Vector(self.Vel.X, self.Vel.Y);
end

function OnCollideWithTerrain(self, terrainID)
	if SceneMan:GetMaterialFromID(terrainID).StructuralIntegrity > (self.Vel.Magnitude * self.Mass * self.Sharpness) * 0.5 then
		self.ToDelete = true;
	end
end