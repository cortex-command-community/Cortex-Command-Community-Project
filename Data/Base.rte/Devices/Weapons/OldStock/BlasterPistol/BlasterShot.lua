function Create(self)
	local trailPar = CreateMOPixel("Old Stock Blaster Pistol Trail Glow", "Base.rte");
	trailPar.Pos = self.Pos;
	trailPar.Vel = self.Vel * 0.1;
	trailPar.Lifetime = 60;
	MovableMan:AddParticle(trailPar);
	self.trailParID = trailPar.UniqueID;
end

function Update(self)
	--A deleted object's memory goes to the next object of its class, which MovableMan:IsParticle accepts, so the trail is found again by its UniqueID.
	local trailPar = not self.ToDelete and MovableMan:FindObjectByUniqueID(self.trailParID);
	if trailPar then
		trailPar.Pos = self.Pos - Vector(self.PrevVel.X, self.PrevVel.Y):SetMagnitude(math.min(self.PrevVel.Magnitude * rte.PxTravelledPerFrame, self.TrailLength) * 0.5);
		trailPar.Vel = self.PrevVel * 0.5;
		trailPar.Lifetime = self.Age + TimerMan.DeltaTimeMS;
	end
	
	if self.Vel:MagnitudeIsLessThan(4) then
		self.ToDelete = true;
	end
end