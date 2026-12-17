function Create(self)
	local glow = CreateMOPixel("Shielder Wall Glow", "Dummy.rte");
	glow.Pos = self.Pos;
	glow.EffectRotAngle = self.RotAngle;
	MovableMan:AddParticle(glow);
	self.glowID = glow.UniqueID;

	self.AngularVel = 0;
	self.baseLifetime = self.Lifetime;
end

function Update(self)
	--A deleted MO's memory goes to the next MO of its class, so the glow is kept by UniqueID and found again here.
	local glow = MovableMan:FindObjectByUniqueID(self.glowID);
	if glow then
		glow.Pos = self.Pos;
		if self.AngularVel ~= 0 then
			glow.EffectRotAngle = self.RotAngle;
		end
		--To-do: add flicker
	end

	self.AngularVel = 0;

	if self.PinStrength == 0 and self.Vel:MagnitudeIsLessThan(1) then
		self.PinStrength = self.Mass;
	else
		self.Vel = Vector();
	end
	
	if self.GibWoundLimit > 0 then
		self.Lifetime = math.max(self.baseLifetime * (1 - self.WoundCount/self.GibWoundLimit), 1);
	end
end

function Destroy(self)
	local glow = MovableMan:FindObjectByUniqueID(self.glowID);
	if glow then
		glow.ToDelete = true;
	end
end