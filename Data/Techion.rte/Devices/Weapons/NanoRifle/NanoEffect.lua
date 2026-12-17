function Create(self)
	--Get the target from Sharpness.
	local target = MovableMan:FindObjectByUniqueID(self.Sharpness);
	if not (target and IsMOSRotating(target)) then
		self.ToDelete = true;
		return;
	end
	self.targetID = target.UniqueID;

	self.healing = target.Team == self.Team;
	self.healMultiplier = target.ModuleName == "Techion.rte" and 1.0 or 0.5;

	--Current number of damage pulses.
	self.pulses = 0;

	--Maximum number of damage pulses to go through before stopping.
	self.maxPulses = 15;

	--Chance of flickering each frame.
	self.flickerChance = 0.9;

	--Length of time between pulses of damage.
	self.pulseTime = 300;

	--Timer for damage.
	self.pulseTimer = Timer();

	--Offset information.
	self.Pos = self.Pos + self.Vel * rte.PxTravelledPerFrame;
	self.targetOffset = SceneMan:ShortestDistance(target.Pos, self.Pos, true);
	self.hitAngle = target.RotAngle;

	self:EnableEmission(true);
end

function Update(self)
	--A deleted object's memory goes to the next object of its class, so the target is found again by its UniqueID each frame instead of kept.
	local target = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);
	if target and IsMOSRotating(target) and not target.ToDelete then
		target = ToMOSRotating(target);
		self.Pos = target.Pos + Vector(self.targetOffset.X, self.targetOffset.Y):RadRotate(target.RotAngle - self.hitAngle);

		--Flicker.
		if math.random() <= self.flickerChance then
			local flicker = CreateMOPixel("Techion.rte/Nanobot Flicker");
			local offset = Vector(target:GetSpriteWidth() * RangeRand(-0.5, 0.5), target:GetSpriteHeight() * RangeRand(-0.5, 0.5)):RadRotate(target.RotAngle);
			flicker.Pos = target.Pos + offset;
			flicker.Vel = offset * (-0.1);
			MovableMan:AddParticle(flicker);
		end

		--Cause damage to enemies, or heal friendlies.
		if self.pulseTimer:IsPastSimMS(self.pulseTime + target.Material.StructuralIntegrity * 2) then
			if IsAttachable(target) then
				local parent = ToAttachable(target):GetParent();
				self.nextTargetID = parent and parent.UniqueID;
				--ParentOffset is a reference into the target, so it's copied because it's only used once the target is gone.
				local parentOffset = ToAttachable(target).ParentOffset;
				self.nextTargetOffset = Vector(parentOffset.X, parentOffset.Y);
			end

			if self.healing then
				if target.WoundCount > 0 then
					local damage = target:RemoveWounds(1);
					local parent = target:GetParent() or target;
					if IsActor(parent) then
						ToActor(parent):AddHealth(damage * self.healMultiplier);
					end
				else
					--Move on to the next target MO to repair.
					self.targetID = nil;
				end
			else
				local woundName = target:GetEntryWoundPresetName();
				if woundName ~= "" then
					local wound = CreateAEmitter(woundName);
					wound.InheritedRotAngleOffset = self.targetOffset.AbsRadAngle + RangeRand(-0.1, 0.1);
					target:AddWound(wound, self.targetOffset + Vector(math.random(-1, 1), math.random(-1, 1)), true);
				end
			end

			self.pulses = self.pulses + 1;
			self.pulseTimer:Reset();
		end

		if self.pulses > self.maxPulses then
			self.ToDelete = true;
		end
	elseif self.nextTargetID then
		self.targetID = self.nextTargetID;
		self.targetOffset = self.nextTargetOffset;
		self.hitAngle = 0;

		self.nextTargetID = nil;
	else
		if self.healing then
			self.ToDelete = true;
		else
			self:GibThis();
		end
	end
end
