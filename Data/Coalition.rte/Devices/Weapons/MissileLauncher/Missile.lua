function Create(self)
	--A deleted MO's memory goes to the next MO of its class, so the target is kept by UniqueID and found again here.
	local target = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);
	target = target and _G["To" .. target.ClassName](target);
	self.turnStrength = 5;
	self.lifeTimer = Timer();
	self.targetSound = CreateSoundContainer("Explosive Device Detonate", "Base.rte");

	if self:NumberValueExists("TargetID") then
		local mo = MovableMan:GetMOFromID(self:GetNumberValue("TargetID"));
		if mo and IsMOSRotating(mo) then
			target = ToMOSRotating(mo);
			self.targetID = target and target.UniqueID;
			self.targetSound:Play(self.Pos);
		end
	end
	
	self.lifeTimer:SetSimTimeLimitMS(self.Lifetime - math.ceil(TimerMan.DeltaTimeMS));
end

function Update(self)
	local target = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);
	target = target and _G["To" .. target.ClassName](target);
	self.GlobalAccScalar = 1/math.sqrt(1 + math.abs(self.Vel.X) * 0.1);
	if target and target.ID ~= rte.NoMOID then
		local targetDist = SceneMan:ShortestDistance(self.Pos, target.Pos, SceneMan.SceneWrapsX);
		if targetDist:MagnitudeIsLessThan(self.Diameter) then
			self:GibThis();
		else
			local targetVel = targetDist:SetMagnitude(self.turnStrength);

			local turnAngle = self.Vel.AbsRadAngle - targetVel.AbsRadAngle;
			turnAngle = turnAngle > math.pi and turnAngle - (math.pi * 2) or (turnAngle < -math.pi and turnAngle + (math.pi * 2) or turnAngle);

			self.Vel = (self.Vel + targetVel):SetMagnitude(self.Vel.Magnitude);
			self.AngularVel = self.AngularVel * 0.5 - (turnAngle * self.turnStrength);
		end
	end

	if self.lifeTimer:IsPastSimTimeLimit() then
		self:GibThis();
	end
end