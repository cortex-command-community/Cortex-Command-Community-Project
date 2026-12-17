function ThreadedUpdate(self)
	if self.Age > self.Lifetime - 100 then
		self.bossOilBombSecondaryGibThisPending = true;
		self:RequestSyncedUpdate();
	end
end

function SyncedUpdate(self)
	--Gibbing makes and removes objects, so it can't happen while other threads may be looking at them.
	if self.bossOilBombSecondaryGibThisPending then
		self.bossOilBombSecondaryGibThisPending = nil;
		local igniter = CreateMOSRotating("Browncoat Boss Oil Bomb Igniter", "Browncoats.rte");
		igniter:SetNumberValue("Secondary", 1);
		igniter.Pos = self.Pos
		igniter.HFlipped = self.HFlipped;
		igniter.Vel = self.Vel
		igniter.AngularVel = self.AngularVel
		igniter.RotAngle = self.RotAngle
		igniter.Team = self.Team;
		MovableMan:AddParticle(igniter);
		self:GibThis();
	end
end
