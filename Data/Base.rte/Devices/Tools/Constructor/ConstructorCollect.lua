function Create(self)
	self.speed = self.Vel.Magnitude;
	if self.Sharpness ~= rte.NoMOID then
		local mo = MovableMan:GetMOFromID(self.Sharpness);
		if mo then
			self.targetID = mo.UniqueID;
			self.Sharpness = 0;
		end
	else
		self.ToDelete = true;
	end
end

function Update(self)
	--A deleted object's memory goes to the next object of its class, so the target is found again by its UniqueID instead of kept.
	local target = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);
	if target and target.ID ~= rte.NoMOID then
		self:NotResting();
		local targetPos = IsHDFirearm(target) and ToHDFirearm(target).MuzzlePos or target.Pos;
		local dist = SceneMan:ShortestDistance(self.Pos, targetPos, SceneMan.SceneWrapsX);
		if dist:MagnitudeIsGreaterThan(self.speed) then
			self.Vel = Vector(dist.X, dist.Y):SetMagnitude(self.speed) - (SceneMan.GlobalAcc * TimerMan.DeltaTimeSecs) * self.GlobalAccScalar;
		else
			self.ToDelete = true;
		end
	else
		self.targetID = nil;
		self.PinStrength = 0;
	end
	
	if self.PinStrength > 0 then
		self.Pos = self.Pos + self.Vel * rte.PxTravelledPerFrame;
	end
end