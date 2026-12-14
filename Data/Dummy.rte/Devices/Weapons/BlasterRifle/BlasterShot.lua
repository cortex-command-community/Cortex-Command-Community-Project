function Create(self)
	self.AirResistance = self.AirResistance * RangeRand(1.0, 1.5);

	local trailPar = CreateMOPixel("Dummy Blaster Trail Glow");
	trailPar.Pos = self.Pos;
	trailPar.Vel = self.Vel * 0.1;
	trailPar.Lifetime = 60;
	MovableMan:AddParticle(trailPar);
	self.trailParID = trailPar.UniqueID;

	self.endPar = CreateMOSParticle("Tiny Smoke Ball 1 Glow Yellow");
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

function Destroy(self)
	self.endPar.Pos = Vector(self.Pos.X, self.Pos.Y) + Vector(self.Vel.X, self.Vel.Y) * 0.16;
	self.endPar.Vel = Vector(self.Vel.X + math.random(-5, 5), self.Vel.Y + math.random(-5, 5)) * 0.5;
	self.endPar.HitsMOs = true;
	self.endPar.Mass = self.Mass;
	self.endPar.Lifetime = self.endPar.Lifetime/(1 + self.Age/self.Lifetime);
	MovableMan:AddParticle(self.endPar);
end