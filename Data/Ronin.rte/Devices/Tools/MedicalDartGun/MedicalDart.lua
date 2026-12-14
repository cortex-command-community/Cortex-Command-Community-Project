function Create(self)
	self.damageResistanceMultiplier = 1.5;
	self.withdrawalIncrement = 0.1;
	self.IgnoresTeamHits = false;
	self.Team = Activity.NOTEAM;
	self.width = 3;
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
					checkPos = checkPos + SceneMan:ShortestDistance(checkPos, self.PrevPos, SceneMan.SceneWrapsX):SetMagnitude(self.width);

					target = ToMOSRotating(foundMO);
					self.targetID = target and target.UniqueID;
					local dist = SceneMan:ShortestDistance(target.Pos, checkPos, SceneMan.SceneWrapsX);
					local stickOffset = Vector(dist.X * target.FlipFactor, dist.Y):RadRotate(-target.RotAngle * target.FlipFactor);

					local woundName = target:GetEntryWoundPresetName();
					if woundName ~= "" then
						local wound = CreateAEmitter(woundName);
						wound.BurstDamage = wound.BurstDamage * self.WoundDamageMultiplier;
						wound.EmitCountLimit = math.ceil(wound.EmitCountLimit * 0.5);
						wound.Scale = wound.Scale * 0.5;
						for em in wound.Emissions do
							em.ParticlesPerMinute = em.ParticlesPerMinute * 0.75;
							em.MaxVelocity = em.MaxVelocity * 0.75;
							em.MinVelocity = em.MinVelocity * 0.75;
						end
						wound.InheritedRotAngleOffset = stickOffset.AbsRadAngle;
						target:AddWound(wound, Vector(stickOffset.X, stickOffset.Y):SetMagnitude(stickOffset.Magnitude - self.width), math.random() < 0.5);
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
	if string.find(parent.Material.PresetName, "Flesh") then
		parent.DamageMultiplier = parent.DamageMultiplier/self.damageResistanceMultiplier;
		self:EnableEmission(true);
		parent = parent:GetRootParent();
		if IsActor(parent) and MovableMan:IsActor(parent) then
			local cross = CreateMOSParticle("Particle Heal Effect", "Base.rte");
			--Not placed by AboveHUDPos, since that goes by how the HUD was last drawn, which can't be allowed to change the simulation
			cross.Pos = parent.Pos + Vector(0, -ToActor(parent).Height * 0.5 - 2);
			MovableMan:AddParticle(cross);
		end
	end
	target = parent;
	self.targetID = target and target.UniqueID;
end

function OnDetach(self, parent)
	if parent and string.find(parent.Material.PresetName, "Flesh") then
		parent.DamageMultiplier = parent.DamageMultiplier * self.damageResistanceMultiplier + self.withdrawalIncrement;
		self:EnableEmission(false);
	end
end