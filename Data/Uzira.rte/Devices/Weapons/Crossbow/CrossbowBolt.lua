function Create(self)
	self.Sharpness = self.Sharpness * RangeRand(0.9, 1.1);
	self.width = math.ceil(self:GetSpriteWidth() * 0.5);
end

function OnCollideWithMO(self, mo, rootMO)
	--A deleted MO's memory goes to the next MO of its class, so the target is kept by UniqueID and found again here.
	local target = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);
	target = target and _G["To" .. target.ClassName](target);
	if not target then
		local trajectoryScalar = math.abs(math.cos(self.RotAngle - self.Vel.AbsRadAngle));

		local dots = math.sqrt(self.PrevVel.Magnitude);
		local trace = Vector((self.PrevVel.Magnitude * rte.PxTravelledPerFrame + self.width) * trajectoryScalar * self.FlipFactor, 0):RadRotate(self.PrevRotAngle);
		for i = 1, dots do
			local checkPos = self.PrevPos + trace * (i/dots);
			local checkPix = SceneMan:GetMOIDPixel(checkPos.X, checkPos.Y);
			if checkPix ~= rte.NoMOID then
				local foundMO = MovableMan:GetMOFromID(checkPix);
				if self.Mass * self.PrevVel.Magnitude * self.Sharpness > foundMO.Material.StructuralIntegrity then
					checkPos = checkPos + SceneMan:ShortestDistance(checkPos, self.PrevPos, SceneMan.SceneWrapsX):SetMagnitude(self.width * 0.5);
					target = ToMOSRotating(foundMO);
					self.targetID = target and target.UniqueID;
					local dist = SceneMan:ShortestDistance(target.Pos, checkPos, SceneMan.SceneWrapsX);
					local stickOffset = Vector(dist.X * target.FlipFactor, dist.Y):RadRotate(-target.RotAngle * target.FlipFactor);

					local woundName = target:GetEntryWoundPresetName();
					local damageMultiplier = math.sqrt(target.WoundDamageMultiplier) + self.WoundDamageMultiplier;
					if woundName ~= "" then
						local wound = CreateAEmitter(woundName);
						wound.EmitCountLimit = math.ceil(wound.EmitCountLimit * 0.5);
						wound.BurstDamage = wound.BurstDamage * damageMultiplier;
						for em in wound.Emissions do
							em.BurstSize = em.BurstSize * damageMultiplier;
							em.ParticlesPerMinute = em.ParticlesPerMinute * 0.5;
							em.MaxVelocity = em.MaxVelocity * 0.5;
							em.MinVelocity = em.MinVelocity * 0.5;
						end
						wound.InheritedRotAngleOffset = stickOffset.AbsRadAngle;
						target:AddWound(wound, Vector(stickOffset.X, stickOffset.Y):SetMagnitude(stickOffset.Magnitude - self.width * 0.5), math.random() < 0.5);
					end
					self.Team = target.Team;
					self.InheritsHFlipped = (self.HFlipped == target.HFlipped) and 1 or -1;
					self.DrawAfterParent = math.random() * target.Radius < self.Radius;

					self.InheritedRotAngleOffset = (self.PrevRotAngle - target.RotAngle) * target.FlipFactor;
					target:AddAttachable(self:Clone(), stickOffset);
					self.ToDelete = true;
				end
				break;
			end
		end
	end
end
function OnAttach(self, parent)
	local target = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);
	target = target and _G["To" .. target.ClassName](target);
	target = parent;
	self.targetID = target and target.UniqueID;
end